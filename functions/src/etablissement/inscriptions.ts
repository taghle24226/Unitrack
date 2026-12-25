import { DocumentSnapshot, Transaction } from 'firebase-admin/firestore';
import { inviter } from './activation';
import { Ctx, dans, empreinte, refus, reserver, ts } from '../noyau';
import { indexer } from '../noyau/recherche';

export const promoDe = (filiere: string, niveau: string) => `${filiere}_${niveau}`;

/** Ce qu'un membre peut lire : sa promotion et les classes qu'il a rejointes. */
export const ciblesDe = (promoId: string, classes: string[]) =>
  [...(promoId ? [promoId] : []), ...classes.map((c) => `classe_${c}`)];

export interface NouvelEtudiant {
  prenom: string; nom: string; email: string; matricule: string; filiere: string; niveau: string; groupe: string; campusId: string;
  /** Déjà connecté : pas d'invitation à envoyer. */
  uid?: string;
}

const cle = (ctx: Ctx, email: string) => dans(ctx.institutionId, 'cles_etudiants').doc(empreinte(email));

/** L'année suit le calendrier de l'établissement, pas l'année civile. */
export function anneeUniversitaire(ctx: Ctx): string {
  const c = ctx.institution.calendrier ?? {};
  const [annee, ...mj] = new Intl.DateTimeFormat('en-CA', { timeZone: c.fuseau ?? 'Africa/Nouakchott' }).format(ctx.maintenant).split('-');
  const debut = mj.join('-') >= (c.debutAnnee ?? '09-01') ? Number(annee) : Number(annee) - 1;
  return `${debut}-${debut + 1}`;
}

/**
 * Inscrit des étudiants. Un étudiant compte une seule fois dans le quota, quel
 * que soit son nombre de classes : c'est l'inscription qui est comptée.
 * Toutes les lectures ont lieu ici, avant la première écriture.
 */
export async function inscrire(tx: Transaction, ctx: Ctx, liste: NouvelEtudiant[]) {
  const effectifs = dans(ctx.institutionId, 'compteurs').doc('effectifs');
  const annee = anneeUniversitaire(ctx);
  const lus: DocumentSnapshot[] = await tx.getAll(effectifs, ...liste.map((e) => cle(ctx, e.email)),
    ...liste.filter((e) => e.matricule).map((e) => dans(ctx.institutionId, 'inscriptions').doc(e.matricule)));
  const doublon = lus.slice(1).find((d) => d.exists);
  if (doublon) throw refus('deja-inscrit', 'Cet email ou ce matricule est déjà inscrit dans l\'établissement.', 'already-exists');
  const actuels = (lus[0].get('etudiants') as number | undefined) ?? 0;
  const max = ctx.institution.quotas?.etudiants as number | undefined;
  if (max !== undefined && actuels + liste.length > max && ctx.institution.depassementAutorise !== true) {
    throw refus('quota-etudiants', `Le quota de ${max} étudiants serait dépassé.`, 'resource-exhausted');
  }
  const sansMatricule = liste.filter((e) => !e.matricule);
  const num = sansMatricule.length
    ? await reserver(tx, dans(ctx.institutionId, 'compteurs'), 'E', Number(annee.slice(0, 4)), sansMatricule.length) : null;
  const libres = [...(num?.numeros ?? [])];
  const faits = liste.map((e) => ({ ...e, matricule: e.matricule || libres.shift()! }));
  num?.valider();
  tx.set(effectifs, { etudiants: actuels + liste.length }, { merge: true });
  for (const { uid, ...e } of faits) {
    const promoId = promoDe(e.filiere, e.niveau);
    tx.create(dans(ctx.institutionId, 'inscriptions').doc(e.matricule), indexer('inscriptions', {
      ...e, promoId, statut: 'active', uid: uid ?? '', annee, creeLe: ts(ctx.maintenant),
      parcours: [{ annee, promoId, groupe: e.groupe, le: ts(ctx.maintenant), motif: 'inscription' }],
    }));
    tx.create(cle(ctx, e.email), { matricule: e.matricule });
    if (!uid) {
      inviter(tx, ctx, ctx.institutionId, ctx.institution.nom, {
        email: e.email, roles: ['etudiant'], prenom: e.prenom, nom: e.nom, inscriptionId: e.matricule,
        promotion: { filiere: e.filiere, niveau: e.niveau, groupe: e.groupe, campusId: e.campusId },
      });
    }
  }
  return faits;
}
