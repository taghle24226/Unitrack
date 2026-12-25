import type { Request } from 'firebase-functions/v2/https';
import type { Response } from 'express';
import { Action, Ctx, dans, db, empreinte, id, interdit, membreActif, pf, refus, seau, texte, versDate } from '../noyau';
import { billet, partageValable } from './billets';

const TYPES: Record<string, number[]> = {
  'application/pdf': [0x25, 0x50, 0x44, 0x46], 'image/png': [0x89, 0x50, 0x4e, 0x47], 'image/jpeg': [0xff, 0xd8, 0xff],
};

/** Reçu de virement : PDF ou image, 3 Mo, contenu vérifié et non déclaré. */
export async function deposerJustificatif(chemin: string, v: unknown): Promise<string> {
  if (v === undefined || v === null) return '';
  const d = v as Record<string, unknown>;
  const octets = Buffer.from(texte(d, 'base64', { max: 4_200_000 }), 'base64');
  if (!octets.length || octets.length > 3 * 1024 * 1024) throw refus('fichier', 'Le justificatif ne doit pas dépasser 3 Mo.', 'invalid-argument');
  const type = Object.entries(TYPES).find(([, m]) => m.every((o, i) => octets[i] === o))?.[0];
  if (!type) throw refus('fichier', 'Le justificatif doit être un PDF, un PNG ou un JPEG.', 'invalid-argument');
  await seau().file(chemin).save(octets, { contentType: type, resumable: false, preconditionOpts: { ifGenerationMatch: 0 } });
  return chemin;
}

/** Le fichier appartient-il à un contenu que ce membre peut ouvrir ? */
async function autorise(ctx: Ctx, chemin: string): Promise<boolean> {
  const [, , dossier, auteur] = chemin.split('/');
  if (auteur === ctx.uid) return true;
  const cibles: string[] = ctx.membre.cibles ?? [];
  const col = (n: string) => dans(ctx.institutionId, n);
  const un = async (n: string, champ: string, op: '==' | 'array-contains' = '==') =>
    (await col(n).where(champ, op, chemin).limit(5).get()).docs;
  switch (dossier) {
    case 'cours':
      return (await un('cours', 'fichiers', 'array-contains'))
        .some((c) => c.get('statut') === 'publie' && (cibles.includes(c.get('cible')) || c.get('enseignantId') === ctx.uid));
    case 'devoirs':
      return (await un('devoirs', 'fichierConsigne')).some((c) => cibles.includes(c.get('cible')) || c.get('enseignantId') === ctx.uid);
    case 'rendus':
      return (await un('rendus', 'fichier')).some((c) => c.get('enseignantId') === ctx.uid);
    case 'messages': {
      // Le chemin d'un fichier de discussion porte la salle : messages/{uid}/{salle}~…
      const salleId = chemin.split('/')[4]?.split('~')[0];
      const salle = salleId ? await col('salles').doc(salleId).get() : null;
      return !!salle?.exists && cibles.includes(`${salle.get('filiere')}_${salle.get('niveau')}`);
    }
    case 'admissions':
      return ctx.droits.has('admissions.gerer');
    default:
      return false;
  }
}

/** Lien de cinq minutes, remis après vérification des droits. */
const ouvrir: Action = {
  acces: { etablissement: [] }, lecture: true,
  async faire(ctx, d) {
    const chemin = texte(d, 'chemin', { max: 600 });
    const p = chemin.split('/');
    if (p[0] !== 'institutions' || p[1] !== ctx.institutionId || p.length !== 5 || p.includes('..')) throw interdit();
    if (!await autorise(ctx, chemin)) throw interdit();
    return billet(ctx, chemin);
  },
};

/** Reçu d'un règlement, ou bon de commande d'un contrat. */
const ouvrirJustificatif: Action = {
  acces: { plateforme: 'facturation' },
  async faire(ctx, d) {
    if (d.contratId) {
      const c = await pf('contrats').doc(id(d, 'contratId')).get();
      if (!c.get('bonCommande.fichier')) throw refus('introuvable', 'Aucun justificatif.', 'not-found');
      return billet(ctx, c.get('bonCommande.fichier'));
    }
    const p = await pf('paiements').doc(id(d, 'paiementId')).get();
    if (!p.get('justificatif')) throw refus('introuvable', 'Aucun justificatif.', 'not-found');
    return billet(ctx, p.get('justificatif'));
  },
};

/** Sert le fichier d'un billet valable. Rien n'est public ni durable. */
export async function telecharger(req: Request, res: Response) {
  res.set({ 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer' });
  if (req.method === 'OPTIONS') return void res.status(204).end();
  const secret = String(req.query.billet ?? '');
  const b = secret ? await pf('billets').doc(empreinte(secret)).get() : null;
  if (!b?.exists || versDate(b.get('expireLe'))! < new Date()) return void res.status(410).send('Lien expiré.');
  // Un membre révoqué entre-temps ne télécharge plus.
  const chemin = b.get('chemin') as string;
  if (chemin.startsWith('institutions/')) {
    const m = await db.doc(`institutions/${chemin.split('/')[1]}/members/${b.get('uid')}`).get();
    if (!membreActif(m.data(), new Date())) return void res.status(403).send('Accès retiré.');
  }
  // Un CV retiré depuis la remise du lien ne se télécharge plus.
  if (b.get('partageId') && !await partageValable(b.get('uid'), b.get('partageId'))) return void res.status(403).send('Accès retiré.');
  const f = seau().file(chemin);
  const [existe] = await f.exists();
  if (!existe) return void res.status(404).send('Fichier introuvable.');
  const [meta] = await f.getMetadata();
  const nom = chemin.startsWith('reseau/cv/') ? 'CV.pdf' : encodeURIComponent(chemin.split('/').pop()!.replace(/^(.*~)?\d{10,}_/, ''));
  const type = meta.contentType ?? 'application/octet-stream';
  // Seuls les formats sans script s'affichent ; le reste se télécharge.
  const affichable = /^(application\/pdf|image\/(png|jpeg|gif|webp)|text\/plain)$/.test(type);
  res.set({ 'Content-Type': type, 'Content-Disposition': `${affichable ? 'inline' : 'attachment'}; filename*=UTF-8''${nom}` });
  f.createReadStream().on('error', () => res.status(500).end()).pipe(res);
}

export const actions: Record<string, Action> = { 'fichier.ouvrir': ouvrir, 'justificatif.ouvrir': ouvrirJustificatif };
