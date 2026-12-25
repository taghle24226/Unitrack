import { HttpsError } from 'firebase-functions/v2/https';

// Ce que l'application et le serveur se promettent pour chaque action. Un champ
// s'ajoute toujours facultatif ; le retirer ou changer son type demande une
// nouvelle version, l'ancienne restant acceptée.

/** Type d'un champ. « ? » : facultatif. */
export type TypeChamp = 'texte' | 'entier' | 'booleen' | 'textes' | 'entiers' | 'objet' | 'objets' | 'montant';
export type Champ = TypeChamp | `${TypeChamp}?`;

/**
 * Effet d'un second envoi identique : `lecture` n'écrit rien, `identique` laisse
 * le même état, `refusee` répond par une erreur stable, `cle` reconnaît la clé
 * envoyée, `nouvelle` crée un autre élément.
 */
export type Repetition = 'lecture' | 'identique' | 'refusee' | 'cle' | 'nouvelle';
export interface Contrat { version: number; entree: Record<string, Champ>; repetition: Repetition }

const VERIFIER: Record<TypeChamp, (v: unknown) => boolean> = {
  texte: (v) => typeof v === 'string',
  entier: (v) => typeof v === 'number' && Number.isSafeInteger(v),
  montant: (v) => typeof v === 'number' && Number.isSafeInteger(v),
  booleen: (v) => typeof v === 'boolean',
  textes: (v) => Array.isArray(v) && v.every((x) => typeof x === 'string'),
  entiers: (v) => Array.isArray(v) && v.every((x) => Number.isSafeInteger(x)),
  objet: (v) => typeof v === 'object' && v !== null && !Array.isArray(v),
  objets: (v) => Array.isArray(v) && v.every((x) => typeof x === 'object' && x !== null && !Array.isArray(x)),
};

/** Refuse une entrée mal formée avant toute lecture. L'action vérifie ensuite les valeurs. */
export function verifierEntree(c: Contrat, d: Record<string, unknown>) {
  for (const [champ, type] of Object.entries(c.entree)) {
    const facultatif = type.endsWith('?');
    const v = d[champ];
    if (v === undefined || v === null || v === '') {
      if (facultatif) continue;
      throw new HttpsError('invalid-argument', `Valeur invalide : ${champ}.`, { cle: 'invalide', champ });
    }
    if (!VERIFIER[(facultatif ? type.slice(0, -1) : type) as TypeChamp](v)) {
      throw new HttpsError('invalid-argument', `Valeur invalide : ${champ}.`, { cle: 'invalide', champ });
    }
  }
}
