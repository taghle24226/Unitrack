import { montantValide } from './argent';
import { Ctx, Donnees, pf, refus } from '../noyau';

export const compteurs = () => pf('compteurs');
export const annee = (ctx: Ctx) => ctx.maintenant.getUTCFullYear();

export function montant(d: Donnees, champ: string, min = 0): number {
  const v = d[champ];
  if (!montantValide(v) || v < min) throw refus('montant', 'Montant invalide : un entier en plus petite unité est attendu.', 'invalid-argument');
  return v;
}
