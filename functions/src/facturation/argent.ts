/**
 * Montants : des entiers, dans la plus petite unité comptable de la devise.
 * 1 234,50 MRU s'écrit 123450. Aucun calcul en virgule flottante.
 *
 * Le nombre de décimales suit ISO 4217. Pour l'ouguiya, la subdivision réelle
 * (1 ouguiya = 5 khoums) n'est pas décimale : ISO fixe 2 décimales, et c'est
 * cette convention comptable qui est retenue.
 */
export const DECIMALES: Record<string, number> = {
  MRU: 2, EUR: 2, USD: 2, DZD: 2, MAD: 2, TND: 3, XOF: 0, XAF: 0,
};

export const deviseConnue = (d: unknown): d is string =>
  typeof d === 'string' && Object.hasOwn(DECIMALES, d);

/** Plafond largement au-dessus d'un contrat, très en dessous de 2^53. */
export const MONTANT_MAX = 1_000_000_000_000;

export const montantValide = (v: unknown): v is number =>
  typeof v === 'number' && Number.isSafeInteger(v) && v >= 0 && v <= MONTANT_MAX;

export interface Tranche { jusqua: number | null; prix: number | null }
export interface Tarif {
  devise: string;
  dureeMois: number;
  tranches: Tranche[];
  optionsModules: Record<string, number>;
}
export interface Ligne { libelle: string; quantite: number; prixUnitaire: number; montant: number }

/**
 * Prix d'une période pour [etudiants] inscrits actifs. `null` : la tranche est
 * sur devis, l'application n'invente pas de prix.
 */
export function prixTranche(tarif: Tarif, etudiants: number): number | null {
  const t = [...tarif.tranches]
    .sort((a, b) => (a.jusqua ?? Infinity) - (b.jusqua ?? Infinity))
    .find((x) => x.jusqua === null || etudiants <= x.jusqua);
  return t?.prix ?? null;
}

export const totalLignes = (lignes: Ligne[]) => lignes.reduce((s, l) => s + l.montant, 0);

export interface SoldeFacture { total: number; credite: number; paye: number; rembourse: number }

/** Reste dû. Négatif : trop-perçu à rendre ou à reporter. */
export const solde = (f: SoldeFacture) => f.total - f.credite - (f.paye - f.rembourse);

export type StatutFacture = 'emise' | 'partielle' | 'payee' | 'annulee';

/** Une facture annulée par un avoir total n'est pas « payée ». */
export function statutFacture(f: SoldeFacture): StatutFacture {
  const net = f.paye - f.rembourse;
  if (f.total - f.credite <= 0 && net <= 0) return 'annulee';
  if (solde(f) <= 0) return 'payee';
  return net > 0 ? 'partielle' : 'emise';
}

/** Revenu mensuel normalisé d'une période payée d'avance, arrondi au plus proche. */
export const mensualise = (montant: number, dureeMois: number) => Math.round(montant / dureeMois);
