import disciplines from './disciplines.json';
import { Motif, Segment, communs, minutesParSemaine, motifs, occurrences } from './creneaux';

// Rapprochement expliqué. Il ne classe personne et n'écarte personne : il dit ce
// qui correspond et ce qui reste à confirmer.

const IDS = new Set(disciplines.map((d) => d.id));
export const disciplineConnue = (id: string) => IDS.has(id);

/**
 * Clés indexées d'une personne. Une spécialité répond aussi aux recherches sur
 * son domaine ; un domaine entier répond à toutes ses spécialités.
 */
export const clesEnseignant = (ids: string[]) => [...new Set(ids.flatMap((id) => (id.includes('.') ? [id, id.split('.')[0]]
  : [id, ...disciplines.filter((d) => d.id.startsWith(`${id}.`)).map((d) => d.id)])))];
/** Disciplines d'une offre qui répondent aux clés d'une personne. */
export const disciplinesCommunes = (offre: string[], cles: string[]) => offre.filter((x) => cles.includes(x));

export interface Annonce {
  disciplines: string[]; niveaux: string[]; ville: string; modalite: string[]; langues: string[]; libres: Segment[]; fuseau: string; flexible?: boolean;
}
export type AConfirmer = 'horaires' | 'niveau' | 'ville' | 'modalite' | 'langue';
export interface Correspondance { disciplines: string[]; creneaux: Motif[]; minutesParSemaine: number; aConfirmer: AConfirmer[] }

const partage = (a: string[], b: string[]) => !a.length || !b.length || a.some((x) => b.includes(x));
const net = (s: string) => s.normalize('NFD').replace(/\p{M}/gu, '').trim().toLowerCase();

/** [fuseau] : celui dans lequel les moments communs sont décrits. */
export function rapprocher(offre: Annonce, dispo: Annonce, fuseau: string): Correspondance {
  const moments = communs(occurrences(offre.libres, offre.fuseau), occurrences(dispo.libres, dispo.fuseau));
  const surPlace = !offre.modalite.includes('distance');
  return {
    disciplines: disciplinesCommunes(offre.disciplines, clesEnseignant(dispo.disciplines)),
    creneaux: motifs(moments, fuseau).slice(0, 20), minutesParSemaine: minutesParSemaine(moments),
    aConfirmer: [
      ...(moments.length ? [] : ['horaires' as const]),
      ...(partage(offre.niveaux, dispo.niveaux) ? [] : ['niveau' as const]),
      ...(surPlace && offre.ville && dispo.ville && net(offre.ville) !== net(dispo.ville) ? ['ville' as const] : []),
      ...(partage(offre.modalite, dispo.modalite) ? [] : ['modalite' as const]),
      ...(partage(offre.langues, dispo.langues) ? [] : ['langue' as const]),
    ],
  };
}
