import { DocumentData, DocumentSnapshot, Transaction } from 'firebase-admin/firestore';
import {
  Action, Ctx, Donnees, booleen, choix, dans, entier, id, journalLocal, limiter, refus, serialiser, texte, textes, transaction, ts, verifierCampus, versDate,
} from '../noyau';
import { deposer } from '../noyau/file';
import { Annonce, rapprocher } from './correspondance';
import { segments } from './creneaux';
import {
  FUSEAU, boite, court, enseignant, equipe, exigerOuvert, exigerRecrutement, idDe, lireCle, lireDisciplines, lireEcheance, lireLangues, lireModalite,
  lireNiveaux, lirePeriode, passe, prevenirFil, rs,
} from './modele';
import { etatDispo } from './profil';

// Offres d'un établissement. Une personne publie, une personne choisit : aucun
// classement et aucun rejet automatique.

const TYPES = ['remplacement', 'reguliere', 'ponctuelle', 'distance'] as const;
const DROIT = (d: string) => ({ etablissement: `recrutement.${d}` });

function lireOffre(ctx: Ctx, d: Donnees) {
  const flexible = booleen(d, 'flexible');
  const montant = d.remuneration ? entier(d, 'remuneration', 1, 100_000_000) : 0;
  return {
    ...lirePeriode(d, { plagesRequises: !flexible }), flexible, disciplines: lireDisciplines(d, 5), matiere: texte(d, 'matiere', { max: 120 }), niveaux: lireNiveaux(d),
    type: choix(d, 'type', TYPES), volumeTotal: entier(d, 'volumeTotal', 0, 60_000, 0), volumeHebdo: entier(d, 'volumeHebdo', 0, 3600, 0), ville: court(d, 'ville', 80),
    lieu: court(d, 'lieu', 160), modalite: lireModalite(d), langues: lireLangues(d), limite: ts(lireEcheance(ctx, d, 'limite')), pieces: textes(d, 'pieces', 8),
    // Facultative, en centièmes de MRU : l'établissement paie, jamais UniTrack.
    remuneration: montant, uniteRemuneration: montant ? choix(d, 'uniteRemuneration', ['heure', 'seance', 'forfait'] as const) : '',
    details: court(d, 'details', 2000), reponseHeures: entier(d, 'reponseHeures', 0, 168, 0),
  };
}
const ENTREE = {
  flexible: 'booleen?', remuneration: 'montant?', uniteRemuneration: 'texte?', du: 'texte', au: 'texte', plages: 'objets?', exceptions: 'textes?', disciplines: 'textes', matiere: 'texte',
  niveaux: 'textes?', type: 'texte', volumeTotal: 'entier?', volumeHebdo: 'entier?', ville: 'texte?', lieu: 'texte?', modalite: 'texte?', langues: 'textes?', limite: 'texte', pieces: 'textes?',
  details: 'texte?', reponseHeures: 'entier?', campusId: 'texte?', cle: 'texte?', id: 'texte?', modele: 'booleen?',
} as const;

/** Offre de l'établissement ouvert, dans le périmètre de campus de l'agent. */
export function mienne(ctx: Ctx, o: DocumentSnapshot): DocumentData {
  if (!o.exists || o.get('institutionId') !== ctx.institutionId) throw refus('introuvable', 'Cette offre n\'existe plus.', 'not-found');
  verifierCampus(ctx, o.get('campusId'));
  return o.data()!;
}

const enregistrer: Action = {
  acces: DROIT('publier'),
  contrat: { version: 1, repetition: 'cle', entree: ENTREE },
  async faire(ctx, d) {
    await exigerOuvert();
    exigerRecrutement(ctx);
    const saisie = lireOffre(ctx, d), campusId = court(d, 'campusId', 200), modele = booleen(d, 'modele');
    verifierCampus(ctx, campusId);
    const campus = campusId ? await dans(ctx.institutionId, 'structures').doc(id(d, 'campusId')).get() : null;
    if (campus && campus.get('type') !== 'campus') throw refus('campus', 'Campus inconnu.', 'invalid-argument');
    const ref = rs('offres').doc(d.id ? id(d, 'id') : idDe('offre', ctx.institutionId, ctx.uid, lireCle(d)));
    return transaction(async (tx) => {
      const o = await tx.get(ref);
      if (d.id) mienne(ctx, o); else if (o.exists) return { id: ref.id };
      const statut = (o.get('statut') ?? 'brouillon') as string;
      if (!['brouillon', 'publiee'].includes(statut)) throw refus('offre-close', 'Cette offre n\'est plus modifiable.');
      tx.set(ref, {
        ...saisie, institutionId: ctx.institutionId, etablissement: ctx.institution.nom, campusId, campus: campus?.get('nom') ?? '', fuseau: ctx.institution.calendrier?.fuseau ?? FUSEAU,
        ville: saisie.ville || (ctx.institution.ville ?? ''), statut, modele: statut === 'brouillon' && modele, version: ((o.get('version') ?? 0) as number) + 1, versionAlerte: o.get('versionAlerte') ?? 0,
        recruteurs: o.get('recruteurs') ?? [ctx.uid], creeLe: o.get('creeLe') ?? ts(ctx.maintenant), majLe: ts(ctx.maintenant), publieeLe: o.get('publieeLe') ?? null,
        clotureLe: null, reponses: o.get('reponses') ?? 0,
      });
      journalLocal(tx, ctx, o.exists ? 'offre.modification' : 'offre.creation', ref.id);
      return { id: ref.id };
    });
  },
};

/** Combien de personnes seront prévenues. Aucun nom n'est communiqué. */
const apercu: Action = {
  acces: DROIT('publier'), lecture: true,
  contrat: { version: 1, repetition: 'lecture', entree: { id: 'texte' } },
  async faire(ctx, d) {
    exigerRecrutement(ctx);
    const o = mienne(ctx, await rs('offres').doc(id(d, 'id')).get());
    const n = await rs('profils').where('alertes', '==', true).where('cles', 'array-contains-any', o.disciplines).count().get();
    return { abonnes: n.data().count, version: o.version, dejaAlertes: o.versionAlerte === o.version };
  },
};

/**
 * Publie la version relue par l'agent. Republier la même version n'alerte
 * personne ; une version modifiée alerte une fois de plus.
 */
const publier: Action = {
  acces: DROIT('publier'),
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', version: 'entier' } },
  async faire(ctx, d) {
    await exigerOuvert();
    exigerRecrutement(ctx);
    const ref = rs('offres').doc(id(d, 'id')), version = entier(d, 'version', 1, 1_000_000);
    const deja = mienne(ctx, await ref.get());
    if (deja.statut === 'publiee' && deja.versionAlerte === version) return;
    await limiter(`offre:${ctx.institutionId}`, 20, 1440, ctx.maintenant);
    await transaction(async (tx) => {
      const o = mienne(ctx, await tx.get(ref));
      if (o.version !== version) throw refus('version-offre', 'Cette offre vient d\'être modifiée. Relisez-la avant de publier.');
      if (!['brouillon', 'publiee'].includes(o.statut)) throw refus('offre-close', 'Cette offre n\'est plus modifiable.');
      if (passe(o.limite, ctx.maintenant)) throw refus('echeance', 'Choisissez une date à venir, dans l\'année.', 'invalid-argument');
      if (o.versionAlerte === version && o.statut === 'publiee') return;
      // Urgence : passé le délai de réponse, l'offre se ferme d'elle-même.
      const delai = new Date(ctx.maintenant.getTime() + o.reponseHeures * 3_600_000);
      const limite = o.reponseHeures && delai < versDate(o.limite)! ? ts(delai) : o.limite;
      tx.update(ref, { statut: 'publiee', limite, modele: false, versionAlerte: version, publieeLe: o.publieeLe ?? ts(ctx.maintenant), majLe: ts(ctx.maintenant) });
      deposer(tx, 'reseau.offre', `${ref.id}:${version}`, { id: ref.id, version }, ctx.maintenant);
      journalLocal(tx, ctx, 'offre.publication', ref.id);
    });
  },
};

/** Arrête la diffusion en cours et rend les anciennes alertes caduques. */
export function clore(tx: Transaction, offreId: string, statut: 'pourvue' | 'annulee' | 'expiree', maintenant: Date) {
  tx.update(rs('offres').doc(offreId), { statut, clotureLe: ts(maintenant), majLe: ts(maintenant) });
  deposer(tx, 'reseau.offre.fin', offreId, { id: offreId }, maintenant);
}

const cloturer: Action = {
  acces: DROIT('cloturer'),
  contrat: { version: 1, repetition: 'refusee', entree: { id: 'texte', statut: 'texte' } },
  async faire(ctx, d) {
    exigerRecrutement(ctx);
    const vers = choix(d, 'statut', ['pourvue', 'annulee'] as const), ref = rs('offres').doc(id(d, 'id'));
    await transaction(async (tx) => {
      const o = mienne(ctx, await tx.get(ref));
      if (!['brouillon', 'publiee', 'expiree'].includes(o.statut)) throw refus('offre-close', 'Cette offre n\'est plus modifiable.');
      clore(tx, ref.id, vers, ctx.maintenant);
      journalLocal(tx, ctx, 'offre.cloture', ref.id, { motif: vers });
    });
  },
};

const supprimer: Action = {
  acces: DROIT('publier'),
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) {
    const ref = rs('offres').doc(id(d, 'id'));
    await transaction(async (tx) => {
      const x = await tx.get(ref);
      if (!x.exists) return;
      if (mienne(ctx, x).statut !== 'brouillon') throw refus('offre-close', 'Clôturez cette offre au lieu de la supprimer.');
      tx.delete(ref);
    });
  },
};

const annonceOffre = (o: DocumentData): Annonce => ({
  disciplines: o.disciplines, niveaux: o.niveaux, ville: o.ville, modalite: [o.modalite], langues: o.langues, libres: segments(o as never), fuseau: o.fuseau, flexible: o.flexible,
});
export const annonceDispo = (x: DocumentData): Annonce => ({
  disciplines: x.disciplines, niveaux: x.niveaux, ville: x.ville, modalite: x.modalites, langues: x.langues, libres: x.libres, fuseau: x.fuseau,
});
/** État réel : une date limite dépassée ferme l'offre avant le balayage. */
export const etatOffre = (o: DocumentData, a: Date) => (o.statut === 'publiee' && passe(o.limite, a) ? 'expiree' : o.statut as string);

const PUBLICS = ['etablissement', 'campus', 'disciplines', 'matiere', 'niveaux', 'type', 'volumeTotal', 'volumeHebdo', 'ville', 'lieu', 'modalite', 'langues', 'limite', 'pieces',
  'remuneration', 'uniteRemuneration', 'details', 'reponseHeures', 'du', 'au', 'plages', 'exceptions', 'flexible', 'fuseau', 'version', 'publieeLe', 'institutionId'];

/** Détail d'une offre pour un enseignant, avec ce qui correspond et pourquoi. */
const lire: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: { id: 'texte' } },
  async faire(ctx, d) {
    const { profil } = await enseignant(ctx);
    const offreId = id(d, 'id'), o = (await rs('offres').doc(offreId).get()).data();
    if (!o || o.statut === 'brouillon') throw refus('introuvable', 'Cette offre n\'existe plus.', 'not-found');
    const [dispos, marque, fil] = await Promise.all([
      rs('disponibilites').where('uid', '==', ctx.uid).where('statut', 'in', ['publiee', 'pause', 'brouillon']).get(),
      boite(ctx.uid, 'offres').doc(offreId).get(), rs('fils').doc(idFil(offreId, ctx.uid, o.institutionId)).get(),
    ]);
    const fuseau = (profil.fuseau ?? FUSEAU) as string, annonce = annonceOffre(o);
    const essais = dispos.docs.map((x) => rapprocher(annonce, annonceDispo(x.data()), fuseau));
    const meilleur = essais.sort((a, b) => b.minutesParSemaine - a.minutesParSemaine)[0]
      ?? rapprocher(annonce, { disciplines: profil.disciplines ?? [], niveaux: profil.niveaux ?? [], ville: profil.ville ?? '', modalite: profil.modalites ?? [], langues: profil.langues ?? [], libres: [], fuseau }, fuseau);
    return {
      offre: serialiser({ id: offreId, statut: etatOffre(o, ctx.maintenant), ...Object.fromEntries(PUBLICS.map((k) => [k, o[k] ?? null])) }),
      correspondance: { ...meilleur, connue: dispos.size > 0, fuseau }, marque: marque.get('marque') ?? '', filId: fil.exists ? fil.id : '',
    };
  },
};
/** Un fil par opportunité, enseignant et établissement : son nom le garantit. */
export const idFil = (contexteId: string, uid: string, institutionId: string) => idDe('fil', contexteId, uid, institutionId);

/** Fiche d'un enseignant disponible, à jour, rapprochée des offres de l'établissement. */
const lireDispo: Action = {
  acces: DROIT('consulter'), lecture: true,
  contrat: { version: 1, repetition: 'lecture', entree: { id: 'texte' } },
  async faire(ctx, d) {
    exigerRecrutement(ctx);
    const dispoId = id(d, 'id');
    const [fiche, etat, offres] = await Promise.all([
      equipe(ctx.institutionId).doc(dispoId).get(), etatDispo(dispoId, ctx.maintenant),
      rs('offres').where('institutionId', '==', ctx.institutionId).where('statut', '==', 'publiee').limit(50).get(),
    ]);
    // Une fiche retirée ou jamais reçue ne dit rien de la personne.
    if (!fiche.exists || etat !== 'publiee') return { etat: fiche.exists ? etat : 'retiree', fiche: null, offres: [] };
    const fuseau = (ctx.institution.calendrier?.fuseau ?? FUSEAU) as string, annonce = annonceDispo(fiche.data()!);
    return {
      etat, fiche: serialiser({ id: dispoId, ...fiche.data() }), fuseau,
      offres: offres.docs.filter((o) => etatOffre(o.data(), ctx.maintenant) === 'publiee')
        .map((o) => ({ id: o.id, matiere: o.get('matiere'), ...rapprocher(annonceOffre(o.data()), annonce, fuseau) })).filter((x) => x.disciplines.length),
    };
  },
};

const marquer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', marque: 'texte?' } },
  async faire(ctx, d) {
    await enseignant(ctx);
    const offreId = id(d, 'id'), marque = choix(d, 'marque', ['sauvegardee', 'refusee', ''] as const, '');
    const ref = boite(ctx.uid, 'offres').doc(offreId);
    if (!marque) return void await ref.delete();
    const o = (await rs('offres').doc(offreId).get()).data();
    if (!o || o.statut === 'brouillon') throw refus('introuvable', 'Cette offre n\'existe plus.', 'not-found');
    await ref.set({ marque, matiere: o.matiere, etablissement: o.etablissement, le: ts(ctx.maintenant) });
  },
};

/** Copie pour le semestre suivant, ou depuis un modèle. Toujours un brouillon. */
const dupliquer: Action = {
  acces: DROIT('publier'),
  contrat: { version: 1, repetition: 'cle', entree: { id: 'texte', cle: 'texte', decalageJours: 'entier?', modele: 'booleen?' } },
  async faire(ctx, d) {
    exigerRecrutement(ctx);
    const o = mienne(ctx, await rs('offres').doc(id(d, 'id')).get()), jours = entier(d, 'decalageJours', 0, 366, 0);
    const decaler = (cle: string) => new Date(Date.parse(cle) + jours * 86_400_000).toISOString().slice(0, 10);
    const ref = rs('offres').doc(idDe('copie', ctx.institutionId, ctx.uid, lireCle(d)));
    const limite = new Date(Math.max(versDate(o.limite)!.getTime() + jours * 86_400_000, ctx.maintenant.getTime() + 7 * 86_400_000));
    await transaction(async (tx) => {
      if ((await tx.get(ref)).exists) return;
      tx.create(ref, {
        ...o, du: decaler(o.du), au: decaler(o.au), exceptions: [], plages: (o.plages as DocumentData[]).map((p) => (p.date ? { ...p, date: decaler(p.date) } : p)), limite: ts(limite),
        statut: 'brouillon', modele: booleen(d, 'modele'), version: 1, versionAlerte: 0, recruteurs: [ctx.uid], reponses: 0, creeLe: ts(ctx.maintenant), majLe: ts(ctx.maintenant), publieeLe: null, clotureLe: null,
      });
    });
    return { id: ref.id };
  },
};

/** Prévient les candidats encore en attente quand l'offre se ferme. */
export async function prevenirCandidats(ctx: Ctx, offreId: string, statut: string) {
  const fils = await rs('fils').where('offreId', '==', offreId).where('statut', 'in', ['demande', 'ouvert']).limit(400).get();
  for (const f of fils.docs) {
    await transaction(async (tx) => {
      const c = (await tx.get(rs('candidatures').doc(f.id))).data();
      if (!c || ['confirmee', 'refusee', 'retiree'].includes(c.etat)) return;
      prevenirFil(tx, ctx, f.data(), f.id, 'enseignant', 'offre-retiree', `fin:${statut}`, { statut });
    }).catch((e) => { if ((e as { code?: unknown }).code !== 6) throw e; });
  }
}

export const actions: Record<string, Action> = {
  'recrutement.offre': enregistrer, 'recrutement.apercu': apercu, 'recrutement.publier': publier, 'recrutement.cloturer': cloturer, 'recrutement.supprimer': supprimer,
  'recrutement.dupliquer': dupliquer, 'recrutement.disponibilite': lireDispo, 'reseau.offre': lire, 'reseau.marquer': marquer,
};
