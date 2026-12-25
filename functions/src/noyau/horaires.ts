// Règles horaires pures : fuseaux, semaines types, chevauchements. Aucun accès
// à la base ; les mêmes servent aux examens, aux heures et aux vacations.

export const MINUTE = 60_000;
/** Instants en millisecondes. La fin n'est pas comprise. */
export interface Intervalle { debut: number; fin: number }

export interface Calendrier {
  fuseau?: string;
  joursOuvres?: number[];
  feries?: { date: string; nom?: string }[];
  suspensions?: { du: string; au: string; nom?: string }[];
  /** Minutes pour passer d'un campus à un autre. 0 : non renseigné. */
  trajetMinutes?: number;
}
export interface Creneau {
  jour: number; heure: string; fin: string; matiere?: string; matiereId?: string; salle?: string; groupe?: string; id?: string; date?: string;
}

const formats = new Map<string, Intl.DateTimeFormat>();
const format = (fuseau: string) => {
  let f = formats.get(fuseau);
  if (!f) {
    f = new Intl.DateTimeFormat('en-CA', {
      timeZone: fuseau, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit',
    });
    formats.set(fuseau, f);
  }
  return f;
};
/** Horloge murale de [fuseau], exprimée comme si elle était en UTC. */
const murale = (t: number, fuseau: string) => {
  const p = Object.fromEntries(format(fuseau).formatToParts(t).map((x) => [x.type, x.value]));
  return Date.UTC(+p.year, +p.month - 1, +p.day, +p.hour, +p.minute, +p.second);
};

/** « 2026-10-05 » et le jour de la semaine (0 = lundi) dans [fuseau]. */
export function jourLocal(t: number, fuseau: string): { cle: string; jour: number; minutes: number } {
  const m = new Date(murale(t, fuseau));
  return { cle: m.toISOString().slice(0, 10), jour: (m.getUTCDay() + 6) % 7, minutes: m.getUTCHours() * 60 + m.getUTCMinutes() };
}

/** Instant où l'horloge de [fuseau] marque [heure] le jour [cle]. */
export function instant(cle: string, heure: string, fuseau: string): number {
  const voulu = Date.parse(`${cle}T${heure}:00Z`);
  let t = voulu;
  // Deux passes suffisent, même autour d'un changement d'heure.
  for (let i = 0; i < 2; i++) t += voulu - murale(t, fuseau);
  return t;
}

export const jourSuivant = (cle: string, n = 1) => new Date(Date.parse(`${cle}T00:00:00Z`) + n * 86_400_000).toISOString().slice(0, 10);
export const jourSemaine = (cle: string) => (new Date(`${cle}T00:00:00Z`).getUTCDay() + 6) % 7;

/** Bout à bout n'est pas un chevauchement ; [marge] ajoute un trajet. */
export const chevauche = (a: Intervalle, b: Intervalle, marge = 0) => a.debut < b.fin + marge && b.debut < a.fin + marge;

/** Pourquoi les cours hebdomadaires n'ont pas lieu ce jour-là. */
export function fermeture(c: Calendrier, cle: string): string | null {
  const f = (c.feries ?? []).find((x) => x.date === cle);
  if (f) return f.nom ?? '';
  const s = (c.suspensions ?? []).find((x) => cle >= x.du && cle <= x.au);
  return s ? s.nom ?? '' : null;
}

/** Une séance à une date précise a toujours lieu, même un jour férié. */
export const aLieu = (s: Creneau, c: Calendrier, cle: string) => (s.date ? s.date === cle : jourSemaine(cle) === s.jour && fermeture(c, cle) === null);

/** Séances tenues qui touchent [fenetre]. */
export function seancesEntre(creneaux: Creneau[], c: Calendrier, fuseau: string, fenetre: Intervalle): (Intervalle & { seance: Creneau; cle: string })[] {
  const r: (Intervalle & { seance: Creneau; cle: string })[] = [];
  const dernier = jourLocal(fenetre.fin, fuseau).cle;
  for (let cle = jourLocal(fenetre.debut, fuseau).cle; cle <= dernier; cle = jourSuivant(cle)) {
    for (const seance of creneaux) {
      if (!aLieu(seance, c, cle)) continue;
      const i = { debut: instant(cle, seance.heure, fuseau), fin: instant(cle, seance.fin, fuseau) };
      if (i.fin > i.debut && chevauche(i, fenetre)) r.push({ ...i, seance, cle });
    }
  }
  return r;
}
