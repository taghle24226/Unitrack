import { DocumentData } from 'firebase-admin/firestore';

/**
 * Recherche dans les listes. Firestore ne sait pas chercher « contient » : le
 * serveur range donc avec chaque dossier les débuts de mots par lesquels on
 * peut le retrouver. L'application prépare la saisie avec la même règle
 * (lib/core/listes/normaliser.dart) ; test/donnees/recherche.json le vérifie.
 */
const LONGUEUR = 40;

/** « Zaïnab Ould-Ahmed » → « zainab ould ahmed ». */
export const normaliser = (s: string) => s.normalize('NFKD').replace(/[\p{M}\u0640]/gu, '').toLowerCase()
  .replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/[^\p{L}\p{N}@.]+/gu, ' ').trim();

const debuts = (s: string) => Array.from({ length: Math.min(s.length, LONGUEUR) }, (_, i) => s.slice(0, i + 1).trimEnd());

export function cles(phrases: unknown[], roles: string[] = []): string[] {
  const vues = new Set<string>();
  for (const p of phrases) {
    if (typeof p !== 'string' || !p) continue;
    const n = normaliser(p);
    for (const x of [n, ...n.split(' ')]) for (const d of debuts(x)) vues.add(d);
  }
  // Une requête n'accepte qu'un « contient » : le rôle voyage avec le mot.
  return [...vues, ...roles.flatMap((r) => [...vues].map((v) => `${r}:${v}`))];
}

const nomComplet = (d: DocumentData) => [`${d.prenom ?? ''} ${d.nom ?? ''}`, `${d.nom ?? ''} ${d.prenom ?? ''}`];

/** Ce par quoi chaque liste se cherche. */
const PHRASES: Record<string, (d: DocumentData) => unknown[]> = {
  inscriptions: (d) => [...nomComplet(d), d.matricule, d.email],
  candidatures: (d) => [...nomComplet(d), d.email, d.telephone],
  documents: (d) => [...nomComplet(d), d.numero, d.matricule],
  reclamations: (d) => [d.etudiantNom, d.reference],
  frais: (d) => [d.nom, d.matricule, d.libelle],
  encaissements: (d) => [d.nom, d.matricule, d.recu, d.reference],
  classes: (d) => [d.nom, d.matiere, ...(d.enseignantsNoms ?? [])],
  members: (d) => [...nomComplet(d), d.email, d.matricule],
};
export const COLLECTIONS_CHERCHABLES = Object.keys(PHRASES);

/** Ajoute à [d] ses clés de recherche. Toute écriture d'une liste passe ici. */
export const indexer = <T extends DocumentData>(collection: keyof typeof PHRASES, d: T): T & { recherche: string[] } =>
  ({ ...d, recherche: cles(PHRASES[collection](d), collection === 'members' ? d.roles ?? [] : []) });
