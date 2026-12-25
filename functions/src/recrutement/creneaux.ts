import { Intervalle, instant, jourLocal, jourSemaine, jourSuivant } from '../noyau/horaires';
import { Plage } from '../noyau/plages';

// Créneaux d'une disponibilité, d'une offre ou d'une mission. Règles pures.

/** Plage hebdomadaire ([jour], 0 = lundi) ou d'une [date], valable de [du] à [au] compris. */
export interface Segment { jour?: number; date?: string; debut: string; fin: string; du: string; au: string; sauf?: string[] }
export interface Periode { du: string; au: string; plages: Plage[]; exceptions: string[] }

export const segments = ({ du, au, plages, exceptions }: Periode): Segment[] => plages
  .filter((p) => !p.date || (p.date >= du && p.date <= au && !exceptions.includes(p.date)))
  .map((p) => (p.date ? { date: p.date, debut: p.debut, fin: p.fin, du: p.date, au: p.date }
    : { jour: p.jour, debut: p.debut, fin: p.fin, du, au, ...(exceptions.length ? { sauf: exceptions } : {}) }));

export interface Occurrence extends Intervalle { cle: string }

/** Chaque date réelle, dans l'ordre. Une année de cinq plages par semaine : 260. */
export function occurrences(liste: Segment[], fuseau: string): Occurrence[] {
  const r: Occurrence[] = [];
  for (const s of liste) {
    const poser = (cle: string) => r.push({ cle, debut: instant(cle, s.debut, fuseau), fin: instant(cle, s.fin, fuseau) });
    if (s.date) { poser(s.date); continue; }
    let cle = jourSuivant(s.du, ((s.jour! - jourSemaine(s.du)) + 7) % 7);
    for (; cle <= s.au; cle = jourSuivant(cle, 7)) if (!s.sauf?.includes(cle)) poser(cle);
  }
  return r.sort((a, b) => a.debut - b.debut);
}

/** Moments communs à deux listes triées. */
export function communs(a: Intervalle[], b: Intervalle[]): Intervalle[] {
  const r: Intervalle[] = [];
  let j0 = 0;
  for (const x of a) {
    while (j0 < b.length && b[j0].fin <= x.debut) j0++;
    for (let j = j0; j < b.length && b[j].debut < x.fin; j++) {
      const debut = Math.max(x.debut, b[j].debut), fin = Math.min(x.fin, b[j].fin);
      if (fin > debut) r.push({ debut, fin });
    }
  }
  return r;
}

export interface Motif { jour: number; debut: string; fin: string; premier: string; dernier: string; fois: number }
const hhmm = (minutes: number) => `${String(Math.floor(minutes / 60)).padStart(2, '0')}:${String(minutes % 60).padStart(2, '0')}`;

/** Regroupe des moments en « le mardi de 15 h à 17 h, 12 fois », vus de [fuseau]. */
export function motifs(liste: Intervalle[], fuseau: string): Motif[] {
  const par = new Map<string, Motif>();
  for (const i of liste) {
    const d = jourLocal(i.debut, fuseau), f = jourLocal(i.fin, fuseau);
    const debut = hhmm(d.minutes), fin = hhmm(f.minutes), cle = `${d.jour} ${debut} ${fin}`;
    const m = par.get(cle);
    if (m) { m.fois++; m.dernier = d.cle; } else par.set(cle, { jour: d.jour, debut, fin, premier: d.cle, dernier: d.cle, fois: 1 });
  }
  return [...par.values()].sort((a, b) => a.jour - b.jour || (a.debut < b.debut ? -1 : 1));
}

/** Ce qui reste de [libre] une fois [pris] réservé, dans le même fuseau. */
function retirerUn(libre: Segment, pris: Segment): Segment[] {
  if (pris.debut >= libre.fin || libre.debut >= pris.fin) return [libre];
  const restes = (base: Segment): Segment[] => [
    ...(libre.debut < pris.debut ? [{ ...base, debut: libre.debut, fin: pris.debut }] : []),
    ...(pris.fin < libre.fin ? [{ ...base, debut: pris.fin, fin: libre.fin }] : []),
  ];
  const jour = (cle: string): Segment => ({ date: cle, debut: '', fin: '', du: cle, au: cle });
  if (libre.date) {
    const vise = pris.date ? pris.date === libre.date
      : pris.jour === jourSemaine(libre.date) && libre.date >= pris.du && libre.date <= pris.au && !pris.sauf?.includes(libre.date);
    return vise ? restes(jour(libre.date)) : [libre];
  }
  if (pris.date) {
    if (jourSemaine(pris.date) !== libre.jour || pris.date < libre.du || pris.date > libre.au || libre.sauf?.includes(pris.date)) return [libre];
    return [{ ...libre, sauf: [...(libre.sauf ?? []), pris.date].sort() }, ...restes(jour(pris.date))];
  }
  if (pris.jour !== libre.jour || pris.du > libre.au || pris.au < libre.du) return [libre];
  // Avant et après la période réservée, la plage entière reste proposée.
  const du = pris.du > libre.du ? pris.du : libre.du, au = pris.au < libre.au ? pris.au : libre.au;
  // Une semaine où la mission n'a pas lieu reste entièrement libre.
  const rendus = (pris.sauf ?? []).filter((x) => x >= du && x <= au && jourSemaine(x) === libre.jour && !libre.sauf?.includes(x));
  const sauf = [...(libre.sauf ?? []), ...rendus].sort();
  return [
    ...rendus.map((x) => ({ ...jour(x), debut: libre.debut, fin: libre.fin })),
    ...(libre.du < du ? [{ ...libre, au: jourSuivant(du, -1) }] : []),
    ...restes({ ...libre, du, au, ...(sauf.length ? { sauf } : {}) }),
    ...(au < libre.au ? [{ ...libre, du: jourSuivant(au) }] : []),
  ];
}
const existe = (s: Segment) => !!s.date || jourSuivant(s.du, ((s.jour! - jourSemaine(s.du)) + 7) % 7) <= s.au;

/** Une réservation d'un autre fuseau se retire date par date. */
export function dansFuseau(liste: Segment[], de: string, vers: string): Segment[] {
  if (de === vers) return liste;
  return occurrences(liste, de).flatMap((o) => {
    const d = jourLocal(o.debut, vers), f = jourLocal(o.fin, vers);
    const un = (cle: string, debut: string, fin: string): Segment => ({ date: cle, debut, fin, du: cle, au: cle });
    if (d.cle === f.cle) return [un(d.cle, hhmm(d.minutes), hhmm(f.minutes))];
    return [un(d.cle, hhmm(d.minutes), '24:00'), ...(f.minutes ? [un(f.cle, '00:00', hhmm(f.minutes))] : [])];
  });
}
export const soustraire = (libres: Segment[], pris: Segment[]) =>
  pris.reduce((r, p) => r.flatMap((l) => retirerUn(l, p)), libres).filter(existe);

/** Minutes par semaine, en moyenne sur la période occupée. */
export function minutesParSemaine(liste: Intervalle[]): number {
  if (!liste.length) return 0;
  const total = liste.reduce((s, i) => s + (i.fin - i.debut) / 60_000, 0);
  const semaines = Math.max(1, Math.ceil((liste[liste.length - 1].fin - liste[0].debut) / (7 * 86_400_000)));
  return Math.round(total / semaines);
}
