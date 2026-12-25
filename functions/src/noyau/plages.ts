import { Intervalle, instant, jourLocal, jourSemaine, jourSuivant } from './horaires';
import { Donnees, entier, objets, refus, texte } from './index';

export const HEURE = /^([01]\d|2[0-3]):[0-5]\d$/;
export const heure = (d: Donnees, champ: string) => {
  const h = texte(d, champ, { max: 5 });
  if (!HEURE.test(h)) throw refus('heure', 'Heure attendue au format HH:MM.', 'invalid-argument');
  return h;
};
export const cleJour = (d: Donnees, champ: string) => {
  const j = texte(d, champ, { max: 10 });
  if (!/^\d{4}-\d{2}-\d{2}$/.test(j) || Number.isNaN(Date.parse(j)) || new Date(j).toISOString().slice(0, 10) !== j) {
    throw refus('date', 'Date attendue au format AAAA-MM-JJ.', 'invalid-argument');
  }
  return j;
};

/** Plage de chaque semaine ([jour]) ou d'une seule [date]. */
export interface Plage { jour?: number; date?: string; debut: string; fin: string }

export function plages(d: Donnees, champ: string, max: number): Plage[] {
  return objets(d, champ, max).map((p) => {
    const r: Plage = { debut: heure(p, 'debut'), fin: heure(p, 'fin') };
    if (r.fin <= r.debut) throw refus('horaire', 'L\'heure de fin doit suivre l\'heure de début.', 'invalid-argument');
    if (p.date) r.date = cleJour(p, 'date'); else r.jour = entier(p, 'jour', 0, 6);
    return r;
  });
}

/** Plages placées sur les jours que touche [fenetre]. */
export function intervallesDe(liste: Plage[], fuseau: string, fenetre: Intervalle): Intervalle[] {
  const r: Intervalle[] = [];
  const dernier = jourLocal(fenetre.fin, fuseau).cle;
  for (let cle = jourLocal(fenetre.debut, fuseau).cle; cle <= dernier; cle = jourSuivant(cle)) {
    for (const p of liste) {
      if (p.date ? p.date === cle : p.jour === jourSemaine(cle)) r.push({ debut: instant(cle, p.debut, fuseau), fin: instant(cle, p.fin, fuseau) });
    }
  }
  return r;
}
