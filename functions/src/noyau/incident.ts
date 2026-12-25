import { AsyncLocalStorage } from 'node:async_hooks';
import { createHash, randomInt } from 'node:crypto';
import { appendFileSync } from 'node:fs';
import { Firestore, Query, Transaction } from 'firebase-admin/firestore';

// Journal technique. Une ligne par appel, sans contenu : ni texte saisi, ni
// email, ni jeton, ni chemin de fichier. Le journal métier (qui a fait quoi) est
// ailleurs, dans la base : « plateforme/v1/journal » et « institutions/*/journal ».

export const VERSION_API = '2026.12';
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const REFERENCE = /^UT-[A-HJ-NP-Z2-9]{8}$/;

/** Référence proposée par l'application si elle est bien formée, sinon neuve. */
export const reference = (v: unknown): string => (typeof v === 'string' && REFERENCE.test(v)
  ? v : `UT-${Array.from({ length: 8 }, () => ALPHABET[randomInt(32)]).join('')}`);

/** Même personne, même code ; impossible de remonter à elle sans la base. */
export const pseudonyme = (uid: string) => (uid ? createHash('sha256').update(`journal:${uid}`).digest('hex').slice(0, 12) : '');

export interface Ligne {
  reference: string; module: string; action: string; code: string; dureeMs: number; tentative: number;
  version: string; lectures: number; acteur: string; pile?: string[];
}

/** Seulement les emplacements dans le code : un message peut citer une donnée. */
export const pile = (e: unknown): string[] => (e instanceof Error ? (e.stack ?? '') : '').split('\n')
  .filter((l) => /^\s+at /.test(l) && !l.includes('node_modules') && !l.includes('node:')).slice(0, 6)
  .map((l) => l.trim().replace(/\(?(?:file:\/\/)?\/[^\s)]*\/([^/\s)]+\/[^/\s)]+)\)?/, '($1)'));

export function tracer(l: Ligne) {
  const texte = JSON.stringify({ severity: l.pile ? 'ERROR' : 'INFO', nature: l.pile ? 'incident' : 'appel', ...l });
  console.log(texte);
  // Lu par les tests et par tool/diagnostic.mjs, sur les émulateurs seulement.
  if (process.env.FUNCTIONS_EMULATOR === 'true' && process.env.UNITRACK_JOURNAL) appendFileSync(process.env.UNITRACK_JOURNAL, `${texte}\n`);
}

// ── Lectures Firestore d'un appel ────────────────────────────────────────────

const compteur = new AsyncLocalStorage<{ n: number }>();
export const compter = <T>(faire: () => Promise<T>) => compteur.run({ n: 0 }, faire);
export const lectures = () => compteur.getStore()?.n ?? 0;

type Methode = (...a: unknown[]) => Promise<unknown>;
const cout = (r: unknown): number => {
  if (Array.isArray(r)) return r.length;
  // Une requête sans résultat coûte une lecture.
  const taille = (r as { size?: unknown } | null)?.size;
  return typeof taille === 'number' ? Math.max(1, taille) : 1;
};
// La lecture d'un document passe elle-même par Firestore.getAll.
for (const [classe, noms] of [[Query, ['get']], [Firestore, ['getAll']], [Transaction, ['get', 'getAll']]] as const) {
  const proto = classe.prototype as unknown as Record<string, Methode>;
  for (const nom of noms) {
    const avant = proto[nom];
    proto[nom] = async function compte(this: unknown, ...a: unknown[]) {
      const r = await avant.apply(this, a);
      const c = compteur.getStore();
      if (c) c.n += cout(r);
      return r;
    };
  }
}
// Un total compte pour une lecture par millier d'entrées parcourues, au moins une.
for (const nom of ['count', 'aggregate'] as const) {
  const proto = Query.prototype as unknown as Record<string, (...a: unknown[]) => { get: Methode }>;
  const avant = proto[nom];
  proto[nom] = function compte(this: unknown, ...a: unknown[]) {
    const q = avant.apply(this, a), lire = q.get.bind(q);
    q.get = async (...x) => { const c = compteur.getStore(); if (c) c.n++; return lire(...x); };
    return q;
  };
}
