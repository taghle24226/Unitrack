import { DocumentData, FieldValue, Transaction } from 'firebase-admin/firestore';
import { Action, Ctx, EMULATEUR, booleen, db, empreinte, id, interdit, limiter, plusJours, refus, seau, texte, transaction, ts } from '../noyau';
import { deposer, traiterAvec } from '../noyau/file';
import { billet } from '../fichiers/billets';
import { config, enseignant, exigerFilOuvert, idDe, lireCle, participant, passe, prevenirFil, rs } from './modele';
import { poserMessage } from './fils';

// CV : rangés en privé, analysés avant tout partage, puis remis à un seul
// destinataire à la fois. Leur contenu n'est ni lu, ni indexé, ni journalisé.

const VERSIONS_MAX = 10;

/** Ce qu'un CV n'a aucune raison de contenir. Un premier filtre, pas une analyse. */
const ACTIFS = /\/(JavaScript|JS|Launch|EmbeddedFiles?|RichMedia|XFA|SubmitForm|ImportData|Encrypt)\b/;
export function examinerPdf(o: Buffer): '' | 'format' | 'actif' {
  if (o.subarray(0, 5).toString('latin1') !== '%PDF-' || !o.subarray(-2048).toString('latin1').includes('%%EOF')) return 'format';
  // Un nom PDF peut être écrit « /J#53 » pour échapper à un filtre naïf.
  const s = o.toString('latin1').replace(/#([0-9a-fA-F]{2})/g, (_, h: string) => String.fromCharCode(parseInt(h, 16)));
  return ACTIFS.test(s) ? 'actif' : '';
}

const deposerCv: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'cle', entree: { nom: 'texte', base64: 'texte', cle: 'texte' } },
  async faire(ctx, d) {
    await enseignant(ctx);
    const c = await config(), max = c.cvMaxMo * 1024 * 1024;
    const nom = texte(d, 'nom', { max: 120 }).replace(/[/\\\p{Cc}]/gu, ' ').trim();
    const octets = Buffer.from(texte(d, 'base64', { max: Math.ceil(max / 3) * 4 + 4 }), 'base64');
    if (!octets.length || octets.length > max) throw refus('cv-taille', `Le CV ne doit pas dépasser ${c.cvMaxMo} Mo.`, 'invalid-argument');
    const probleme = examinerPdf(octets);
    if (probleme) throw refus(probleme === 'format' ? 'cv-format' : 'cv-actif', probleme === 'format' ? 'Ce fichier n\'est pas un PDF lisible.' : 'Ce PDF contient un script, une pièce jointe ou un mot de passe.', 'invalid-argument');
    await limiter(`cv:${ctx.uid}`, 20, 1440, ctx.maintenant);
    const ref = rs('cvs').doc(idDe('cv', ctx.uid, lireCle(d))), chemin = `reseau/cv/${ctx.uid}/${ref.id}.pdf`;
    if ((await ref.get()).exists) return { id: ref.id };
    // Le fichier d'abord : s'il reste seul après une panne, le balayage l'efface.
    await seau().file(chemin).save(octets, { contentType: 'application/pdf', resumable: false });
    await transaction(async (tx) => {
      const [moi, tous] = await Promise.all([tx.get(ref), tx.get(rs('cvs').where('uid', '==', ctx.uid))]);
      if (moi.exists) return;
      if (tous.size >= VERSIONS_MAX) throw refus('cv-nombre', `Vous pouvez garder ${VERSIONS_MAX} versions. Supprimez-en une.`);
      tx.create(ref, {
        uid: ctx.uid, nom, taille: octets.length, empreinte: empreinte(octets.toString('base64')), chemin, statut: 'quarantaine', version: Math.max(0, ...tous.docs.map((x) => x.get('version') as number)) + 1,
        creeLe: ts(ctx.maintenant), expireLe: ts(plusJours(ctx.maintenant, c.cvJours)),
      });
      deposer(tx, 'reseau.cv', ref.id, { id: ref.id }, ctx.maintenant);
    });
    return { id: ref.id };
  },
};

/** Marque reconnue par l'analyseur de démonstration, sans être un vrai virus. */
const MARQUE_TEST = 'UNITRACK-FICHIER-INFECTE-DE-TEST';
/**
 * Aucun antivirus n'est branché. Hors émulateur, un CV reste donc en quarantaine
 * et ne peut être envoyé à personne : c'est voulu.
 */
traiterAvec('reseau.cv', async ({ id: cvId }) => {
  const c = await config();
  if (!EMULATEUR || c.analyse !== 'demo') return;
  const ref = rs('cvs').doc(cvId), cv = (await ref.get()).data();
  if (!cv || cv.statut !== 'quarantaine') return;
  const [octets] = await seau().file(cv.chemin).download();
  const infecte = octets.includes(MARQUE_TEST) || !!examinerPdf(octets) || empreinte(octets.toString('base64')) !== cv.empreinte;
  await ref.update({ statut: infecte ? 'rejete' : 'sain', analyse: 'demo' });
  if (infecte) await seau().file(cv.chemin).delete({ ignoreNotFound: true });
});

const partager: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { cvId: 'texte', filId: 'texte', confirme: 'booleen' } },
  async faire(ctx, d) {
    const cvId = id(d, 'cvId'), filId = id(d, 'filId');
    if (!booleen(d, 'confirme')) throw refus('confirmation', 'Confirmez l\'envoi du CV à ce destinataire.');
    const c = await config(), ref = rs('partages').doc(idDe('partage', cvId, filId));
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, filId);
      const [cv, p] = await Promise.all([tx.get(rs('cvs').doc(cvId)), tx.get(ref)]);
      if (a.cote !== 'enseignant' || cv.get('uid') !== ctx.uid) throw interdit();
      exigerFilOuvert(a.fil);
      if (cv.get('statut') !== 'sain') throw refus('cv-attente', 'Ce CV n\'a pas encore été vérifié. Il ne peut pas être envoyé.');
      if (p.get('statut') === 'actif' && !passe(p.get('expireLe'), ctx.maintenant)) return;
      const n = ((p.get('envois') ?? 0) as number) + 1, expireLe = ts(plusJours(ctx.maintenant, c.cvJours));
      tx.set(ref, { uid: ctx.uid, cvId, filId, institutionId: a.fil.institutionId, etablissement: a.fil.etablissement, nom: cv.get('nom'), version: cv.get('version'), statut: 'actif', envois: n, partageLe: ts(ctx.maintenant), expireLe, ouvertures: p.get('ouvertures') ?? 0 });
      // Un partage prolonge la conservation du fichier, sans la rendre illimitée.
      tx.update(cv.ref, { expireLe });
      poserMessage(tx, ctx, a, `cv-${ref.id}-${n}`, { type: 'cv', cible: ref.id, texte: cv.get('nom') });
      prevenirFil(tx, ctx, a.fil, filId, 'etablissement', 'message', `cv:${ref.id}:${n}`, { n: a.fil.messages + 1 });
    });
    return { id: ref.id };
  },
};

/** Coupe les prochains téléchargements. Une copie déjà enregistrée reste. */
const revoquer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) {
    const ref = rs('partages').doc(id(d, 'id'));
    await transaction(async (tx) => {
      const p = await tx.get(ref);
      if (p.get('uid') !== ctx.uid) throw interdit();
      if (p.get('statut') === 'actif') tx.update(ref, { statut: 'revoque', revoqueLe: ts(ctx.maintenant), motif: 'enseignant' });
    });
  },
};

/** Droit de lire un partage, relu à l'ouverture puis au téléchargement. */
async function partageLisible(ctx: Ctx, partageId: string): Promise<{ p: DocumentData; nom: string; chemin: string }> {
  const p = (await rs('partages').doc(partageId).get()).data();
  if (!p) throw interdit();
  const a = await participant(null, ctx, p.filId, 'recrutement.cv');
  if (a.cote === 'etablissement' && (p.statut !== 'actif' || passe(p.expireLe, ctx.maintenant) || a.fil.statut === 'bloque')) throw refus('cv-retire', 'Ce CV n\'est plus partagé avec vous.', 'permission-denied');
  const cv = (await rs('cvs').doc(p.cvId).get()).data();
  if (cv?.statut !== 'sain') throw refus('cv-retire', 'Ce CV n\'est plus partagé avec vous.', 'permission-denied');
  return { p, nom: a.nom, chemin: cv.chemin };
}

const ouvrir: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'nouvelle', entree: { cvId: 'texte?', partageId: 'texte?' } },
  async faire(ctx, d) {
    if (d.cvId) {
      const cv = await rs('cvs').doc(id(d, 'cvId')).get();
      if (cv.get('uid') !== ctx.uid) throw interdit();
      if (cv.get('statut') === 'rejete') throw refus('cv-rejete', 'Ce fichier a été refusé par l\'analyse.');
      return billet(ctx, cv.get('chemin'));
    }
    const partageId = id(d, 'partageId'), { p, nom, chemin } = await partageLisible(ctx, partageId);
    if (p.uid !== ctx.uid) {
      const lot = db.batch(), ref = rs('partages').doc(partageId);
      lot.create(ref.collection('acces').doc(), { nom, etablissement: p.etablissement, le: ts(ctx.maintenant) });
      lot.update(ref, { ouvertures: FieldValue.increment(1), ouvertLe: ts(ctx.maintenant) });
      await lot.commit();
    }
    return billet(ctx, chemin, partageId);
  },
};
export const verifierPartage = async (uid: string, partageId: string, maintenant: Date) => {
  try { await partageLisible({ uid, maintenant } as Ctx, partageId); return true; } catch { return false; }
};

/** Efface le fichier et ferme tous ses partages. */
export async function effacer(cvId: string, maintenant: Date, uid?: string) {
  const ref = rs('cvs').doc(cvId);
  const chemin = await transaction(async (tx: Transaction) => {
    const [cv, partages] = await Promise.all([tx.get(ref), tx.get(rs('partages').where('cvId', '==', cvId))]);
    if (!cv.exists) return '';
    if (uid !== undefined && cv.get('uid') !== uid) throw interdit();
    partages.docs.filter((p) => p.get('statut') === 'actif').forEach((p) => tx.update(p.ref, { statut: 'revoque', revoqueLe: ts(maintenant), motif: uid ? 'supprime' : 'expire' }));
    tx.delete(ref);
    return cv.get('chemin') as string;
  });
  if (chemin) await seau().file(chemin).delete({ ignoreNotFound: true });
}
const supprimer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) { await effacer(id(d, 'id'), ctx.maintenant, ctx.uid); },
};

/** Conservation : pièces expirées, puis fichiers sans fiche depuis un jour. */
export async function nettoyer(maintenant: Date) {
  const vieux = await rs('cvs').where('expireLe', '<=', ts(maintenant)).limit(100).get();
  for (const x of vieux.docs) await effacer(x.id, maintenant);
  const finis = await rs('partages').where('statut', '==', 'actif').where('expireLe', '<=', ts(maintenant)).limit(400).get();
  const lot = db.batch();
  finis.docs.forEach((p) => lot.update(p.ref, { statut: 'expire' }));
  await lot.commit();
  let orphelins = 0, pageToken: string | undefined;
  do {
    const [fichiers, suivant] = await seau().getFiles({ prefix: 'reseau/cv/', maxResults: 300, autoPaginate: false, pageToken });
    pageToken = (suivant as { pageToken?: string } | null)?.pageToken;
    const anciens = fichiers.filter((f) => maintenant.getTime() - Date.parse(String(f.metadata.timeCreated)) > 86_400_000);
    if (!anciens.length) continue;
    const fiches = await db.getAll(...anciens.map((f) => rs('cvs').doc(f.name.split('/').pop()!.replace(/\.pdf$/, ''))));
    for (const [i, f] of anciens.entries()) if (!fiches[i].exists) { await f.delete({ ignoreNotFound: true }); orphelins++; }
  } while (pageToken);
  return { expires: vieux.size, partages: finis.size, orphelins };
}

export const actions: Record<string, Action> = { 'cv.deposer': deposerCv, 'cv.partager': partager, 'cv.revoquer': revoquer, 'cv.ouvrir': ouvrir, 'cv.supprimer': supprimer };
