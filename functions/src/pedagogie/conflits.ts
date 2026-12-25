import { Intervalle, MINUTE, chevauche } from '../noyau/horaires';

// Un conflit est une impossibilité : la même salle, les mêmes étudiants ou la
// même personne deux fois au même moment. Un avertissement est à vérifier par
// une personne ; il n'empêche jamais d'enregistrer.

export interface Occupation extends Intervalle {
  nature: 'examen' | 'cours';
  libelle: string;
  salle: string;
  promoId: string;
  /** Vide : toute la promotion. */
  groupe: string;
  personnes: string[];
}
export interface Contexte {
  /** Campus d'une salle, '' s'il n'est pas connu. */
  campus: (salle: string) => string;
  trajetMinutes: number;
  indisponibilites: Intervalle[];
  /** Raison de fermeture ce jour-là, `null` si les cours ont lieu. */
  jourFerie: string | null;
  jourOuvre: boolean;
  places: number;
  effectif: number;
}
export interface Constat { type: string; libelle?: string; debut?: string; fin?: string; places?: number; effectif?: number; minutes?: number }

export const net = (s: unknown) => String(s ?? '').trim().toLowerCase().replace(/\s+/g, ' ');

export function analyser(e: Occupation, autres: Occupation[], c: Contexte): { conflits: Constat[]; avertissements: Constat[] } {
  const conflits: Constat[] = [], avertissements: Constat[] = [];
  const avec = (type: string, x: Occupation): Constat => ({
    type, libelle: x.libelle, debut: new Date(x.debut).toISOString(), fin: new Date(x.fin).toISOString(),
  });
  for (const x of autres) {
    const partage = x.personnes.some((p) => e.personnes.includes(p));
    if (chevauche(e, x)) {
      if (e.salle && net(x.salle) === net(e.salle)) conflits.push(avec(`salle-${x.nature}`, x));
      if (x.promoId === e.promoId && (!x.groupe || !e.groupe || net(x.groupe) === net(e.groupe))) conflits.push(avec(`promotion-${x.nature}`, x));
      if (partage) conflits.push(avec(`surveillant-${x.nature}`, x));
    } else if (partage && c.trajetMinutes > 0) {
      const [de, a] = [c.campus(x.salle), c.campus(e.salle)];
      if (de && a && de !== a && chevauche(e, x, c.trajetMinutes * MINUTE)) avertissements.push({ ...avec('trajet', x), minutes: c.trajetMinutes });
    }
  }
  if (c.indisponibilites.some((i) => chevauche(e, i))) avertissements.push({ type: 'indisponible' });
  if (c.jourFerie !== null) avertissements.push({ type: 'ferie', libelle: c.jourFerie });
  else if (!c.jourOuvre) avertissements.push({ type: 'jour-ferme' });
  if (c.places > 0 && c.effectif > c.places) avertissements.push({ type: 'places', places: c.places, effectif: c.effectif });
  if (!e.personnes.length) avertissements.push({ type: 'sans-surveillant' });
  return { conflits, avertissements };
}
