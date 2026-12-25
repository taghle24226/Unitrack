import { DocumentData, Transaction } from 'firebase-admin/firestore';
import { Action, Ctx, dans, etab, refus, ts, versDate } from '../noyau';
import { Calendrier, Creneau, Intervalle, MINUTE, chevauche, jourLocal, jourSuivant, seancesEntre } from '../noyau/horaires';
import { cleJour, intervallesDe } from '../noyau/plages';
import { Segment, dansFuseau, occurrences, segments, soustraire } from './creneaux';
import { FUSEAU, affiliations, enseignant, lireDoc, lireRequete, rs } from './modele';

// Agenda privé d'un enseignant, tous établissements réunis. Il n'est lu que par
// lui ; un établissement apprend au plus « indisponible ».

export interface Occupe extends Intervalle {
  nature: 'cours' | 'examen' | 'mission' | 'indisponible'; libelle: string; etablissement: string; institutionId: string; lieu: string; distance: boolean; ref: string;
}

/** Semestre d'un jour « AAAA-MM-JJ » : un planning ne vaut que pour le sien. */
export function semestreDe(cal: { semestres?: { code: string; debut: string; fin: string }[] }, cle: string): string {
  const j = cle.slice(5);
  return (cal.semestres ?? []).find((s) => (s.debut <= s.fin ? j >= s.debut && j <= s.fin : j >= s.debut || j <= s.fin))?.code ?? '';
}

export async function occupations(tx: Transaction | null, uid: string, fenetre: Intervalle, maintenant: Date): Promise<Occupe[]> {
  const chez = await affiliations(uid, maintenant, tx ?? undefined);
  const parEtab = await Promise.all(chez.map(async (institutionId): Promise<Occupe[]> => {
    const ici = (c: string) => dans(institutionId, c);
    const [inst, matieres, edts, examens, indispo] = await Promise.all([
      lireDoc(tx, etab(institutionId)), lireRequete(tx, ici('matieres').where('enseignantId', '==', uid)),
      lireRequete(tx, ici('edt').where('estActuelle', '==', true)),
      lireRequete(tx, ici('examens').where('surveillantId', '==', uid).where('debut', '>=', ts(new Date(fenetre.debut - 600 * MINUTE))).where('debut', '<', ts(new Date(fenetre.fin)))),
      lireDoc(tx, ici('indisponibilites').doc(uid)),
    ]);
    const cal = (inst.get('calendrier') ?? {}) as Calendrier & Parameters<typeof semestreDe>[0];
    const fuseau = cal.fuseau ?? FUSEAU, nom = (inst.get('nom') ?? '') as string;
    const miennes = new Set(matieres.docs.map((m) => m.id));
    const semestre = semestreDe(cal, jourLocal(maintenant.getTime(), fuseau).cle);
    const base = { etablissement: nom, institutionId, distance: false };
    return [
      ...edts.docs.flatMap((x) => seancesEntre(((x.get('creneaux') ?? []) as Creneau[]).filter((s) => miennes.has(s.matiereId ?? '')), cal, fuseau, fenetre)
        .filter((s) => s.seance.date || semestreDe(cal, s.cle) === semestre)
        .map((s): Occupe => ({ ...base, nature: 'cours', libelle: s.seance.matiere ?? '', lieu: s.seance.salle ?? '', debut: s.debut, fin: s.fin, ref: `${x.id}:${s.seance.jour}:${s.seance.heure}` }))),
      ...examens.docs.filter((x) => x.get('annule') !== true).map((x): Occupe => ({
        ...base, nature: 'examen', libelle: x.get('matiere') ?? '', lieu: x.get('salle') ?? '', debut: versDate(x.get('debut'))!.getTime(), fin: versDate(x.get('fin'))!.getTime(), ref: x.id,
      })),
      ...intervallesDe(indispo.get('plages') ?? [], fuseau, fenetre).map((i): Occupe => ({ ...base, ...i, nature: 'indisponible', libelle: '', lieu: '', ref: '' })),
    ];
  }));
  const missions = await lireRequete(tx, rs('engagements').where('uid', '==', uid).where('statut', '==', 'confirme'));
  return [
    ...parEtab.flat(),
    ...missions.docs.flatMap((m) => occurrences(segments(m.data() as never), m.get('fuseau')).map((o): Occupe => ({
      debut: o.debut, fin: o.fin, nature: 'mission', libelle: m.get('matiere') ?? '', etablissement: m.get('etablissement') ?? '', institutionId: m.get('institutionId'),
      lieu: m.get('lieu') ?? '', distance: m.get('modalite') === 'distance', ref: m.id,
    }))),
  ].filter((o) => chevauche(o, fenetre)).sort((a, b) => a.debut - b.debut);
}

/** Ce qui empêche une mission. Le trajet compte entre deux lieux différents. */
export function genes(mission: { debut: number; fin: number }[], occupe: Occupe[], m: { institutionId: string; distance: boolean; trajetMinutes: number }) {
  return occupe.filter((o) => o.nature !== 'indisponible' && mission.some((i) => chevauche(i, o,
    m.distance || o.distance || o.institutionId === m.institutionId ? 0 : m.trajetMinutes * MINUTE)));
}

/** Plages encore proposées, une fois les missions retirées. */
export function libresApres(dispo: DocumentData, engagements: DocumentData[]): Segment[] {
  const pris = engagements.filter((e) => e.statut === 'confirme' || (e.statut === 'annule' && e.libere !== true))
    .flatMap((e) => dansFuseau(segments(e as never), e.fuseau, dispo.fuseau));
  return soustraire(segments(dispo as never), pris);
}

const FENETRE_MAX = 100 * 86_400_000;
const lire: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: { du: 'texte', au: 'texte' } },
  async faire(ctx, d) {
    const { profil } = await enseignant(ctx);
    // Un jour de marge de chaque côté : le lecteur peut être dans un autre fuseau.
    const debut = Date.parse(cleJour(d, 'du')) - 86_400_000, fin = Date.parse(jourSuivant(cleJour(d, 'au'))) + 86_400_000;
    if (fin <= debut || fin - debut > FENETRE_MAX) throw refus('periode-longue', 'Choisissez trois mois au plus.', 'invalid-argument');
    const liste = await occupations(null, ctx.uid, { debut, fin }, ctx.maintenant);
    const trajet = ((profil.trajetMinutes ?? 0) as number) * MINUTE;
    const reels = liste.filter((o) => o.nature !== 'indisponible');
    return {
      trajetMinutes: profil.trajetMinutes ?? 0,
      evenements: liste.map((o) => {
        const avec = reels.filter((x) => x !== o && o.nature !== 'indisponible' && !(x.ref === o.ref && x.debut === o.debut)
          && chevauche(o, x, o.distance || x.distance || o.institutionId === x.institutionId ? 0 : trajet));
        return {
          nature: o.nature, libelle: o.libelle, etablissement: o.etablissement, lieu: o.lieu, distance: o.distance, ref: o.ref,
          debut: new Date(o.debut).toISOString(), fin: new Date(o.fin).toISOString(),
          conflit: avec.some((x) => chevauche(o, x)) ? 'double' : avec.length ? 'trajet' : '',
        };
      }),
    };
  },
};

/** Heures ouvrées sans cours, examen ni mission. Rien n'est publié. */
const suggerer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: {} },
  async faire(ctx: Ctx) {
    const { profil } = await enseignant(ctx);
    const fuseau = (profil.fuseau ?? FUSEAU) as string, du = jourLocal(ctx.maintenant.getTime(), fuseau).cle, au = jourSuivant(du, 56);
    const occupe = await occupations(null, ctx.uid, { debut: ctx.maintenant.getTime(), fin: Date.parse(jourSuivant(au)) }, ctx.maintenant);
    const pris = new Map<string, Segment>();
    for (const o of occupe) {
      const [s] = dansFuseau([{ date: new Date(o.debut).toISOString().slice(0, 10), debut: new Date(o.debut).toISOString().slice(11, 16), fin: new Date(o.fin).toISOString().slice(11, 16), du: '', au: '' }], 'UTC', fuseau);
      if (!s.date) continue;
      const jour = (new Date(`${s.date}T00:00:00Z`).getUTCDay() + 6) % 7;
      pris.set(`${jour} ${s.debut} ${s.fin}`, { jour, debut: s.debut, fin: s.fin, du, au });
    }
    const libres = soustraire([0, 1, 2, 3, 4].map((jour) => ({ jour, debut: '08:00', fin: '18:00', du, au })), [...pris.values()]);
    const minutes = (h: string) => +h.slice(0, 2) * 60 + +h.slice(3);
    return { fuseau, plages: libres.filter((s) => minutes(s.fin) - minutes(s.debut) >= 60).map(({ jour, debut, fin }) => ({ jour, debut, fin })) };
  },
};

export const actions: Record<string, Action> = { 'agenda.lire': lire, 'agenda.suggerer': suggerer };
