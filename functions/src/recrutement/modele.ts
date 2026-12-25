import { DocumentData, DocumentReference, DocumentSnapshot, Query, QuerySnapshot, Transaction, WriteBatch } from 'firebase-admin/firestore';
import {
  Ctx, Donnees, EMULATEUR, choix, dans, date, db, droitsDe, empreinte, etab, id, interdit, membreActif, refus, texte, textes, versDate,
} from '../noyau';
import { deposer } from '../noyau/file';
import { cleJour, plages } from '../noyau/plages';
import { Periode, Segment, occurrences, segments } from './creneaux';
import { disciplineConnue } from './correspondance';

// UniTrack Connect. Tout vit sous « reseau/v1 », hors des établissements : rien
// de ce qui leur appartient n'est ouvert pour recruter.

export const rs = (collection: string) => db.collection(`reseau/v1/${collection}`);
export const boite = (uid: string, collection = 'notifications') => rs('boites').doc(uid).collection(collection);
export const equipe = (institutionId: string, collection = 'disponibilites') => rs('equipes').doc(institutionId).collection(collection);
export const FUSEAU = 'Africa/Nouakchott';

export interface Config { actif: boolean; push: boolean; cvMaxMo: number; cvJours: number; analyse: string }
/** Fermé tant que la plateforme ne l'ouvre pas ; ouvert sur les émulateurs. */
export async function config(): Promise<Config> {
  const d = (await rs('parametres').doc('config').get()).data() ?? {};
  return { actif: d.actif ?? EMULATEUR, push: d.push ?? false, cvMaxMo: d.cvMaxMo ?? 5, cvJours: d.cvJours ?? 365, analyse: d.analyse ?? (EMULATEUR ? 'demo' : '') };
}
export async function exigerOuvert(): Promise<Config> {
  const c = await config();
  if (!c.actif) throw refus('reseau-ferme', 'Les opportunités ne sont pas encore ouvertes.');
  return c;
}

// ── Qui parle ────────────────────────────────────────────────────────────────

/** Établissements où la personne enseigne aujourd'hui. */
export async function affiliations(uid: string, a: Date, tx?: Transaction): Promise<string[]> {
  const q = db.collectionGroup('members').where('uid', '==', uid);
  const s = tx ? await tx.get(q) : await q.get();
  return s.docs.filter((m) => membreActif(m.data(), a) && (m.get('roles') as string[]).includes('enseignant')).map((m) => m.ref.parent.parent!.id);
}
export async function enseignant(ctx: Ctx): Promise<{ profil: DocumentData; chez: string[] }> {
  await exigerOuvert();
  const [profil, chez] = await Promise.all([rs('profils').doc(ctx.uid).get(), affiliations(ctx.uid, ctx.maintenant)]);
  if (!chez.length) throw refus('affiliation', 'Réservé aux enseignants d\'un établissement.', 'permission-denied');
  return { profil: profil.data() ?? {}, chez };
}

/** Un compte étudiant ne recrute jamais, même avec un autre rôle. */
export const peutRecruter = (m: DocumentData | undefined, droit: string, a: Date): m is DocumentData =>
  membreActif(m, a) && !(m.roles as string[]).includes('etudiant') && droitsDe(m).has(droit);
export function exigerRecrutement(ctx: Ctx) {
  if (ctx.membre.roles.includes('etudiant')) throw interdit();
  if (ctx.institution.recrutement?.actif !== true) throw refus('recrutement-ferme', 'Votre établissement n\'a pas activé le recrutement.');
}

export type Cote = 'enseignant' | 'etablissement';
export interface Acteur { cote: Cote; fil: DocumentData; ref: DocumentReference; nom: string; institution: DocumentData }
export type Lecteur = Transaction | null;
export const lireDoc = (tx: Lecteur, ref: DocumentReference): Promise<DocumentSnapshot> => (tx ? tx.get(ref) : ref.get());
export const lireRequete = (tx: Lecteur, q: Query): Promise<QuerySnapshot> => (tx ? tx.get(q) : q.get());

/**
 * Vérifie à chaque appel que la personne participe au fil : l'enseignant, ou un
 * recruteur affecté dont le mandat est encore actif. L'établissement ouvert dans
 * l'application n'entre pas en compte.
 */
export async function participant(tx: Lecteur, ctx: Ctx, filId: string, droit = 'recrutement.repondre'): Promise<Acteur> {
  const ref = rs('fils').doc(filId);
  const fil = (await lireDoc(tx, ref)).data();
  if (!fil) throw interdit();
  const institution = (await lireDoc(tx, etab(fil.institutionId))).data() ?? {};
  if (fil.enseignantId === ctx.uid) return { cote: 'enseignant', fil, ref, nom: fil.enseignant, institution };
  if (!(fil.recruteurs as string[]).includes(ctx.uid)) throw interdit();
  const m = (await lireDoc(tx, dans(fil.institutionId, 'members').doc(ctx.uid))).data();
  if (!peutRecruter(m, droit, ctx.maintenant) || institution.recrutement?.actif !== true || institution.acces !== 'complet') throw interdit();
  return { cote: 'etablissement', fil, ref, nom: `${m.prenom ?? ''} ${m.nom ?? ''}`.trim(), institution };
}
export const autre = (c: Cote): Cote => (c === 'enseignant' ? 'etablissement' : 'enseignant');
export function exigerFilOuvert(fil: DocumentData) {
  if (fil.statut === 'demande') throw refus('contact-attente', 'La demande de contact n\'est pas encore acceptée.');
  if (fil.statut !== 'ouvert') throw refus('fil-ferme', 'Cette discussion est fermée.');
}

// ── Lecture des saisies ──────────────────────────────────────────────────────

export const MODALITES = ['presentiel', 'distance', 'hybride'] as const;
export const LANGUES = ['fr', 'ar', 'en'] as const;
export const NIVEAUX = ['L1', 'L2', 'L3', 'M1', 'M2', 'D', 'BTS', 'autre'] as const;
const parmi = (d: Donnees, champ: string, valeurs: readonly string[]) => {
  const v = textes(d, champ, 12);
  if (v.some((x) => !valeurs.includes(x))) throw refus('invalide', `Valeur invalide : ${champ}.`, 'invalid-argument');
  return v;
};
export function lireDisciplines(d: Donnees, max: number): string[] {
  const v = textes(d, 'disciplines', max);
  if (!v.length || v.some((x) => !disciplineConnue(x))) throw refus('discipline', 'Choisissez au moins une discipline.', 'invalid-argument');
  return v;
}
export const lireNiveaux = (d: Donnees) => parmi(d, 'niveaux', NIVEAUX);
export const lireLangues = (d: Donnees) => parmi(d, 'langues', LANGUES);
export const lireModalites = (d: Donnees) => parmi(d, 'modalites', MODALITES);
export const lireModalite = (d: Donnees) => choix(d, 'modalite', MODALITES, 'presentiel');

/** Période d'un an au plus, avec ses plages et ses dates exclues. */
export function lirePeriode(d: Donnees, { plagesRequises = true } = {}): Periode {
  const du = cleJour(d, 'du'), au = cleJour(d, 'au');
  if (au < du) throw refus('periode', 'La fin doit suivre le début.', 'invalid-argument');
  if (Date.parse(au) - Date.parse(du) > 366 * 86_400_000) throw refus('periode-longue', 'La période ne dépasse pas un an.', 'invalid-argument');
  const p = plages(d, 'plages', 40);
  const exceptions = textes(d, 'exceptions', 60);
  exceptions.forEach((x) => cleJour({ x }, 'x'));
  if (plagesRequises && !occurrences(segments({ du, au, plages: p, exceptions }), FUSEAU).length) {
    throw refus('creneaux', 'Aucun créneau ne tombe pendant cette période.', 'invalid-argument');
  }
  return { du, au, plages: p, exceptions: [...exceptions].sort() };
}
export const lireEcheance = (ctx: Ctx, d: Donnees, champ: string, maxJours = 366) => {
  const e = date(d, champ);
  if (e <= ctx.maintenant || e.getTime() - ctx.maintenant.getTime() > maxJours * 86_400_000) throw refus('echeance', 'Choisissez une date à venir, dans l\'année.', 'invalid-argument');
  return e;
};
/** Même clé, même identifiant : un double envoi ne crée rien de plus. */
export const idDe = (...parties: string[]) => empreinte(parties.join('|')).slice(0, 32);
export const lireCle = (d: Donnees) => id(d, 'cle');
export const court = (d: Donnees, champ: string, max: number) => texte(d, champ, { max, facultatif: true });
export const passe = (v: unknown, a: Date) => { const d = versDate(v); return d !== null && d <= a; };

// ── Avis ─────────────────────────────────────────────────────────────────────

export type TypeAvis = 'offre' | 'offre-retiree' | 'disponibilite' | 'contact' | 'contact-accepte' | 'contact-refuse' | 'message' | 'candidature' | 'etat' | 'entretien'
  | 'entretien-rappel' | 'proposition' | 'confirmation' | 'annulation' | 'a-affecter' | 'vacataire' | 'affiliation' | 'resume' | 'expiration' | 'aide';
export interface Avis {
  /** Le même événement ne prévient qu'une fois la même personne. */
  cle: string;
  type: TypeAvis;
  lien: { ecran: 'offre' | 'disponibilite' | 'fil' | 'engagement' | 'opportunites' | 'recrutement' | 'aide'; id: string; institutionId?: string };
  uids?: string[];
  /** Agents habilités d'un établissement ; [uids] restreint aux affectés. */
  equipe?: { institutionId: string; droit: string };
  /** Mots affichés dans l'application, jamais sur l'écran verrouillé. */
  detail?: Record<string, string | number>;
}
export const prevenir = (w: Transaction | WriteBatch, maintenant: Date, a: Avis, quand = maintenant) =>
  deposer(w, 'reseau.avis', a.cle, a as unknown as DocumentData, maintenant, quand);

/** Prévient l'autre côté d'un fil. */
export const prevenirFil = (w: Transaction | WriteBatch, ctx: Ctx, fil: DocumentData, filId: string, vers: Cote, type: TypeAvis, cle: string, detail: Avis['detail'] = {}) =>
  prevenir(w, ctx.maintenant, {
    cle: `${filId}:${cle}`, type, lien: { ecran: 'fil', id: filId, institutionId: vers === 'etablissement' ? fil.institutionId : '' },
    detail: { titre: fil.titre ?? '', ...detail },
    ...(vers === 'enseignant' ? { uids: [fil.enseignantId] } : { uids: fil.recruteurs, equipe: { institutionId: fil.institutionId, droit: 'recrutement.repondre' } }),
  });

export type { Segment };
