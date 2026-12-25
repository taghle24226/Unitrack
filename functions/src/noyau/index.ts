import { createHash, randomBytes, randomInt } from 'node:crypto';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import {
  DocumentData, DocumentReference, FieldValue, Firestore, Timestamp, Transaction, getFirestore,
} from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError, FunctionsErrorCode } from 'firebase-functions/v2/https';
import { Contrat } from './contrat';
import droitsParRole from '../droits.json';

if (!getApps().length) initializeApp();
export const db: Firestore = getFirestore();
export const auth = getAuth();
export const seau = () => getStorage().bucket(process.env.BUCKET_UNITRACK
  ?? `${process.env.GCLOUD_PROJECT}.firebasestorage.app`);

/** Horloge contrôlée, prestataire simulé : uniquement sur les émulateurs. */
export const EMULATEUR = process.env.FUNCTIONS_EMULATOR === 'true';

// ── Refus ────────────────────────────────────────────────────────────────────

/** [cle] est stable : l'application la traduit. [message] sert de repli. */
export const refus = (cle: string, message: string, code: FunctionsErrorCode = 'failed-precondition') =>
  new HttpsError(code, message, { cle });
export const interdit = () =>
  refus('interdit', 'Vous n\'avez pas l\'autorisation d\'effectuer cette action.', 'permission-denied');
const invalide = (champ: string) =>
  new HttpsError('invalid-argument', `Valeur invalide : ${champ}.`, { cle: 'invalide', champ });

// ── Lecture des paramètres reçus ─────────────────────────────────────────────

export type Donnees = Record<string, unknown>;

export function texte(d: Donnees, champ: string, { max = 200, facultatif = false } = {}): string {
  const v = d[champ];
  if ((v === undefined || v === null || v === '') && facultatif) return '';
  if (typeof v !== 'string') throw invalide(champ);
  const s = v.trim();
  if ((!s && !facultatif) || s.length > max) throw invalide(champ);
  return s;
}

/** Identifiant de document : jamais de « / », qui changerait de collection. */
export function id(d: Donnees, champ: string): string {
  const s = texte(d, champ, { max: 200 });
  if (!/^[\w.\-]+$/.test(s) || s === '.' || s === '..' || /^__.*__$/.test(s)) throw invalide(champ);
  return s;
}

export function email(d: Donnees, champ = 'email', facultatif = false): string {
  const s = texte(d, champ, { max: 200, facultatif }).toLowerCase();
  if (s && !/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(s)) throw invalide(champ);
  return s;
}

export function entier(d: Donnees, champ: string, min: number, max: number, defaut?: number): number {
  const v = d[champ] ?? defaut;
  if (typeof v !== 'number' || !Number.isSafeInteger(v) || v < min || v > max) throw invalide(champ);
  return v;
}

export function choix<T extends string>(d: Donnees, champ: string, valeurs: readonly T[], defaut?: T): T {
  const v = d[champ] ?? defaut;
  if (!valeurs.includes(v as T)) throw invalide(champ);
  return v as T;
}

export const booleen = (d: Donnees, champ: string, defaut = false): boolean => {
  const v = d[champ] ?? defaut;
  if (typeof v !== 'boolean') throw invalide(champ);
  return v;
};

export function textes(d: Donnees, champ: string, max = 50): string[] {
  const v = d[champ] ?? [];
  if (!Array.isArray(v) || v.length > max || v.some((x) => typeof x !== 'string' || x.length > 200)) throw invalide(champ);
  return [...new Set(v as string[])];
}

export function objets(d: Donnees, champ: string, max = 100): Donnees[] {
  const v = d[champ] ?? [];
  if (!Array.isArray(v) || v.length > max
      || v.some((x) => typeof x !== 'object' || x === null || Array.isArray(x))) throw invalide(champ);
  return v as Donnees[];
}

export function date(d: Donnees, champ: string): Date;
export function date(d: Donnees, champ: string, facultatif: true): Date | null;
export function date(d: Donnees, champ: string, facultatif = false): Date | null {
  const v = d[champ];
  if ((v === undefined || v === null || v === '') && facultatif) return null;
  const t = typeof v === 'string' ? new Date(v) : null;
  if (!t || Number.isNaN(t.getTime()) || t.getUTCFullYear() < 2000 || t.getUTCFullYear() > 2100) throw invalide(champ);
  return t;
}

export function fuseau(d: Donnees, champ = 'fuseau'): string {
  const f = texte(d, champ, { max: 60, facultatif: true }) || 'Africa/Nouakchott';
  try {
    new Intl.DateTimeFormat('fr', { timeZone: f });
    return f;
  } catch {
    throw refus('fuseau', 'Fuseau horaire inconnu.', 'invalid-argument');
  }
}

/** Dates en texte ISO : le client n'a pas à connaître le format Firestore. */
export function serialiser(v: unknown): unknown {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (Array.isArray(v)) return v.map(serialiser);
  if (v && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, serialiser(x)]));
  return v;
}

// ── Emplacements ─────────────────────────────────────────────────────────────

export const pf = (collection: string) => db.collection(`plateforme/v1/${collection}`);
export const etab = (institutionId: string) => db.collection('institutions').doc(institutionId);
export const dans = (institutionId: string, collection: string) => etab(institutionId).collection(collection);

// ── Secrets à usage unique ───────────────────────────────────────────────────

export const jeton = () => randomBytes(24).toString('base64url');
export const empreinte = (s: string) => createHash('sha256').update(s).digest('hex');
/** Sans 0/O ni 1/I : le code se lit à voix haute. */
export const code = (n: number) => Array.from({ length: n },
  () => 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'[randomInt(32)]).join('');

// ── Dates ────────────────────────────────────────────────────────────────────

export const JOUR = 86_400_000;
export const plusJours = (d: Date, n: number) => new Date(d.getTime() + n * JOUR);
/** 31 janvier + 1 mois = 28 ou 29 février, jamais le 3 mars. */
export function plusMois(d: Date, n: number): Date {
  const r = new Date(d);
  const jour = r.getUTCDate();
  r.setUTCDate(1);
  r.setUTCMonth(r.getUTCMonth() + n);
  const dernier = new Date(Date.UTC(r.getUTCFullYear(), r.getUTCMonth() + 1, 0)).getUTCDate();
  r.setUTCDate(Math.min(jour, dernier));
  return r;
}
export const ts = (d: Date) => Timestamp.fromDate(d);
export const versDate = (v: unknown): Date | null => (v instanceof Timestamp ? v.toDate() : null);

export async function lireHorloge(): Promise<Date> {
  if (!EMULATEUR) return new Date();
  const d = await pf('demo').doc('horloge').get();
  const decalage = d.get('decalageJours');
  return typeof decalage === 'number' ? plusJours(new Date(), decalage) : new Date();
}

// ── Contexte d'un appel ──────────────────────────────────────────────────────

export type PermissionPlateforme = 'proprietaire' | 'etablissements' | 'offres' | 'facturation' | 'assistance' | 'audit';
export type Droit = string;

export interface Ctx {
  uid: string;
  email: string;
  /** Second facteur vérifié à la connexion. */
  secondFacteur: boolean;
  emailVerifie: boolean;
  connecteLe: Date | null;
  maintenant: Date;
  /** Adresse de l'appelant, pour limiter les abus des actions publiques. */
  origine: string;
  institutionId: string;
  institution: DocumentData;
  membre: DocumentData;
  droits: Set<Droit>;
}

export function droitsDe(membre: DocumentData): Set<Droit> {
  const roles: string[] = Array.isArray(membre.roles) ? membre.roles : [];
  const table = droitsParRole as Record<string, string[]>;
  return new Set([...roles.flatMap((r) => table[r] ?? []), ...(Array.isArray(membre.droits) ? membre.droits : [])]);
}
export const TOUS_DROITS = new Set(Object.values(droitsParRole).flat());
export const ROLES = Object.keys(droitsParRole);

export function membreActif(m: DocumentData | undefined, a: Date): m is DocumentData {
  if (!m || m.statut !== 'actif') return false;
  const du = versDate(m.accesDu), au = versDate(m.accesAu);
  return (!du || du <= a) && (!au || a < au);
}

/** Une délégation limitée à des campus ne vaut que pour eux. */
export function verifierCampus(ctx: Ctx, campusId: string | undefined | null) {
  const perimetre: string[] = Array.isArray(ctx.membre.campus) ? ctx.membre.campus : [];
  if (perimetre.length && !perimetre.includes(campusId ?? '')) {
    throw refus('campus', 'Ce campus est en dehors de votre périmètre.', 'permission-denied');
  }
}

export const exiger = (ctx: Ctx, droit: Droit) => {
  if (!ctx.droits.has(droit)) throw interdit();
};

// ── Transactions ─────────────────────────────────────────────────────────────

/**
 * Le serveur ferme une transaction restée trop longtemps derrière une autre.
 * Rien n'a été écrit : on recommence au lieu de répondre « erreur interne ».
 * La bibliothèque ne reprend d'elle-même que les conflits ordinaires.
 */
export const transactionFermee = (e: unknown): boolean => {
  const { code: c, message: m } = (e ?? {}) as { code?: unknown; message?: unknown };
  return c === 3 && typeof m === 'string' && /transaction (is invalid or closed|has expired|was already)/i.test(m);
};

export async function transaction<T>(faire: (tx: Transaction) => Promise<T>, essais = 4): Promise<T> {
  for (let n = 1; ; n++) {
    try {
      return await db.runTransaction(faire);
    } catch (e) {
      if (n >= essais || !transactionFermee(e)) throw e;
      await new Promise((r) => setTimeout(r, 50 * n + Math.random() * 100));
    }
  }
}

// ── Écritures communes ───────────────────────────────────────────────────────

type Ecrivain = Transaction | FirebaseFirestore.WriteBatch;
const poser = (w: Ecrivain | null, ref: DocumentReference, d: DocumentData) =>
  (w ? (w as FirebaseFirestore.WriteBatch).create(ref, d) : ref.create(d));

/** Journal de la plateforme : écrit ici seulement, jamais modifié. */
export const journaliser = (w: Ecrivain | null, ctx: Ctx, action: string, cible: string,
  detail: DocumentData = {}, institutionId = '') =>
  poser(w, pf('journal').doc(), {
    action, cible, detail, institutionId, uid: ctx.uid, email: ctx.email, le: ts(ctx.maintenant),
    ecritLe: FieldValue.serverTimestamp(),
  });

/** Journal propre à un établissement, lisible par sa direction. */
export const journalLocal = (w: Ecrivain | null, ctx: Ctx, action: string, cible: string, detail: DocumentData = {}) =>
  poser(w, dans(ctx.institutionId, 'journal').doc(), {
    action, cible, detail, uid: ctx.uid, nom: `${ctx.membre.prenom ?? ''} ${ctx.membre.nom ?? ''}`.trim(),
    le: ts(ctx.maintenant), ecritLe: FieldValue.serverTimestamp(),
  });

/**
 * Messages à envoyer. Aucun service d'envoi n'est branché : le message attend
 * dans cette file, que l'équipe de la plateforme consulte et transmet.
 */
export const courriel = (w: Ecrivain | null, ctx: Ctx, m: { a: string; sujet: string; corps: string; lien?: string; code?: string; institutionId?: string }) =>
  poser(w, pf('courriels').doc(), {
    ...m, statut: EMULATEUR ? 'simule' : 'aEnvoyer', demonstration: EMULATEUR, creeLe: ts(ctx.maintenant),
  });

/**
 * Numéro sans trou ni doublon : le compteur est lu dans la transaction, puis
 * écrit avec la pièce. À lire avant toute écriture.
 */
export async function reserver(tx: Transaction, compteurs: FirebaseFirestore.CollectionReference, serie: string, annee: number, n = 1) {
  const ref = compteurs.doc(`${serie}-${annee}`);
  const dernier = ((await tx.get(ref)).get('dernier') as number | undefined) ?? 0;
  return {
    numeros: Array.from({ length: n }, (_, i) => `${serie}-${annee}-${String(dernier + i + 1).padStart(5, '0')}`),
    valider: () => tx.set(ref, { dernier: dernier + n }),
  };
}

/** Au plus [max] essais par [minutes] pour une même clé. */
export async function limiter(cle: string, max: number, minutes: number, a: Date) {
  const ref = pf('limites').doc(empreinte(cle));
  await transaction(async (tx) => {
    const d = (await tx.get(ref)).data();
    const depuis = versDate(d?.depuis);
    const recent = depuis !== null && a.getTime() - depuis.getTime() < minutes * 60_000;
    const n = recent ? (d!.n as number) + 1 : 1;
    if (n > max) throw refus('trop-essais', 'Trop de tentatives. Réessayez dans quelques minutes.', 'resource-exhausted');
    tx.set(ref, { n, depuis: recent ? d!.depuis : ts(a) });
  });
}

// ── Table des actions ────────────────────────────────────────────────────────

export type Acces =
  | 'public'
  | 'connecte'
  | { plateforme: PermissionPlateforme }
  | { etablissement: Droit | Droit[] };

export interface Action {
  acces: Acces;
  /** Dans contrats.ts pour les modules d'origine. */
  contrat?: Contrat;
  /** Connexion de moins de dix minutes exigée. */
  recente?: boolean;
  /** Reste possible quand l'établissement est en lecture seule. */
  lecture?: boolean;
  /** Reste possible même suspendu : factures et assistance. */
  toujours?: boolean;
  faire(ctx: Ctx, d: Donnees): Promise<unknown>;
}

/**
 * Réunit les actions de plusieurs modules. Deux modules qui enregistrent le même
 * nom arrêtent le démarrage : sans cela, l'un remplacerait l'autre en silence.
 */
export function assembler(modules: Record<string, { actions: Record<string, Action> }>): Record<string, Action> {
  const tout: Record<string, Action> = {}, origine: Record<string, string> = {};
  for (const [module, { actions }] of Object.entries(modules)) {
    for (const [nom, action] of Object.entries(actions)) {
      if (Object.hasOwn(tout, nom)) throw new Error(`Action « ${nom} » enregistrée deux fois : ${origine[nom]} et ${module}.`);
      tout[nom] = action;
      origine[nom] = module;
    }
  }
  return tout;
}
