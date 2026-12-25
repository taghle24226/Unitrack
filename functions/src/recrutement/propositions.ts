import { DocumentData, FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import {
  Action, Ctx, booleen, dans, db, entier, etab, id, journalLocal, plusJours, refus, serialiser, texte, transaction, ts, verifierCampus, versDate,
} from '../noyau';
import { rattacher } from '../etablissement';
import { cleJour } from '../noyau/plages';
import { Occupe, genes, occupations } from './agenda';
import { minutesParSemaine, occurrences, segments } from './creneaux';
import { FINS, noterEtat, poserMessage } from './fils';
import { FUSEAU, autre, court, enseignant, exigerFilOuvert, exigerRecrutement, idDe, lireCle, lireModalite, lirePeriode, participant, prevenir, prevenirFil, rs } from './modele';
import { clore } from './offres';
import { recalculer } from './profil';

// Proposition, double accord et engagement. Le conflit est vérifié au dernier
// moment, dans la transaction qui réserve : deux accords simultanés pour la même
// personne passent l'un après l'autre par le même verrou.

const verrou = (uid: string) => rs('verrous').doc(uid);

/** Côté établissement : « indisponible », sans dire où, pourquoi, ni avec qui. */
const occupeAilleurs = (cote: string, liste: Occupe[]) => (cote === 'enseignant'
  ? new HttpsError('failed-precondition', 'Ce créneau chevauche un de vos engagements.', { cle: 'conflit-agenda', conflits: liste.slice(0, 5).map(resume) })
  : refus('indisponible', 'L\'enseignant n\'est pas disponible sur tout ce créneau.'));
const resume = (o: Occupe) => ({ nature: o.nature, libelle: o.libelle, etablissement: o.etablissement, debut: new Date(o.debut).toISOString(), fin: new Date(o.fin).toISOString() });

async function conflits(tx: FirebaseFirestore.Transaction | null, ctx: Ctx, uid: string, p: DocumentData, trajetMinutes: number) {
  const mission = occurrences(segments(p as never), p.fuseau).filter((o) => o.fin > ctx.maintenant.getTime());
  if (!mission.length) throw refus('periode-passee', 'Cette période est terminée. Modifiez les dates.');
  // Un trajet peut relier la veille au soir ou le lendemain matin.
  const fenetre = { debut: mission[0].debut - 86_400_000, fin: mission[mission.length - 1].fin + 86_400_000 };
  const occupe = await occupations(tx, uid, fenetre, ctx.maintenant);
  return { mission, occupe, genes: genes(mission, occupe, { institutionId: p.institutionId, distance: p.modalite === 'distance', trajetMinutes }) };
}

/** Une proposition active par fil. La suivante, de l'un ou de l'autre, la remplace. */
const proposer: Action = {
  acces: 'connecte',
  contrat: {
    version: 1, repetition: 'cle', entree: {
      filId: 'texte', cle: 'texte', du: 'texte', au: 'texte', plages: 'objets', exceptions: 'textes?', matiere: 'texte?', modalite: 'texte?', lieu: 'texte?', message: 'texte?', remplace: 'texte?',
    },
  },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), pid = idDe('proposition', lireCle(d), ctx.uid);
    const periode = lirePeriode(d), modalite = lireModalite(d), lieu = court(d, 'lieu', 160), message = court(d, 'message', 600);
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, filId), ref = a.ref.collection('propositions').doc(pid);
      const [deja, c, avant, profil] = await Promise.all([
        tx.get(ref), tx.get(rs('candidatures').doc(filId)), a.fil.propositionId ? tx.get(a.ref.collection('propositions').doc(a.fil.propositionId)) : null, tx.get(rs('profils').doc(a.fil.enseignantId)),
      ]);
      if (deja.exists) return;
      exigerFilOuvert(a.fil);
      if (FINS.includes(c.get('etat'))) throw refus('candidature-close', 'Cette candidature est terminée.');
      const p = {
        ...periode, modalite, lieu, matiere: court(d, 'matiere', 120) || a.fil.titre || '', fuseau: a.institution.calendrier?.fuseau ?? FUSEAU, institutionId: a.fil.institutionId, etablissement: a.fil.etablissement,
        par: a.cote, statut: 'active', accords: { enseignant: a.cote === 'enseignant', etablissement: a.cote === 'etablissement' }, creeLe: ts(ctx.maintenant),
      };
      const { genes: liste } = await conflits(tx, ctx, a.fil.enseignantId, p, profil.get('trajetMinutes') ?? 0);
      // L'enseignant voit son conflit tout de suite. L'établissement l'apprend
      // aussi maintenant, pour ne pas faire perdre de temps aux deux.
      if (liste.length) throw occupeAilleurs(a.cote, liste);
      if (avant?.get('statut') === 'active') tx.update(avant.ref, { statut: 'remplacee' });
      tx.create(ref, p);
      poserMessage(tx, ctx, a, pid, { type: 'proposition', texte: message, cible: pid }, { propositionId: pid });
      noterEtat(tx, ctx, filId, a.cote, 'proposition');
      prevenirFil(tx, ctx, a.fil, filId, autre(a.cote), 'proposition', `p:${pid}`, { etablissement: a.fil.etablissement });
    });
    return { id: pid };
  },
};

/** Avant d'accepter : ce qui gêne, dit en détail au seul enseignant. */
const verifier: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: { filId: 'texte', propositionId: 'texte' } },
  async faire(ctx, d) {
    const a = await participant(null, ctx, id(d, 'filId'));
    const [p, profil] = await Promise.all([a.ref.collection('propositions').doc(id(d, 'propositionId')).get(), rs('profils').doc(a.fil.enseignantId).get()]);
    if (!p.exists) throw refus('introuvable', 'Cette proposition n\'existe plus.', 'not-found');
    const r = await conflits(null, ctx, a.fil.enseignantId, p.data()!, profil.get('trajetMinutes') ?? 0);
    if (a.cote === 'etablissement') return { libre: !r.genes.length };
    const missions = r.occupe.filter((o) => o.nature === 'mission');
    const max = (profil.get('hebdoMax') ?? 0) as number, prevues = minutesParSemaine([...r.mission, ...missions].sort((x, y) => x.debut - y.debut));
    return { libre: !r.genes.length, conflits: r.genes.slice(0, 5).map(resume), hebdoMinutes: prevues, hebdoMax: max, depasse: max > 0 && prevues > max };
  },
};

/** Second accord : réserve, ou refuse. Rejoué, il ne réserve pas deux fois. */
const confirmer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', propositionId: 'texte', accepter: 'booleen' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), pid = id(d, 'propositionId'), oui = booleen(d, 'accepter');
    return transaction(async (tx) => {
      const a = await participant(tx, ctx, filId), ref = a.ref.collection('propositions').doc(pid);
      const uid = a.fil.enseignantId as string;
      const [prop, serrure] = await Promise.all([tx.get(ref), tx.get(verrou(uid))]);
      const p = prop.data();
      if (!p) throw refus('introuvable', 'Cette proposition n\'existe plus.', 'not-found');
      if (p.statut === 'confirmee' && oui) return { engagementId: pid };
      if (p.statut !== 'active') throw refus('proposition-close', 'Une autre proposition a remplacé celle-ci.');
      exigerFilOuvert(a.fil);
      if (!oui) {
        tx.update(ref, { statut: 'refusee' });
        poserMessage(tx, ctx, a, `${pid}-refus`, { type: 'systeme', cible: pid, detail: { evenement: 'proposition-refusee' } }, { propositionId: '' });
        noterEtat(tx, ctx, filId, a.cote, 'discussion');
        prevenirFil(tx, ctx, a.fil, filId, autre(a.cote), 'proposition', `${pid}:refus`, { refus: 1 });
        return {};
      }
      if (p.accords[a.cote]) throw refus('accord-attendu', 'L\'accord de l\'autre personne est attendu.');
      const [offre, profil, dispos, engagements, membre] = await Promise.all([
        a.fil.offreId ? tx.get(rs('offres').doc(a.fil.offreId)) : null, tx.get(rs('profils').doc(uid)), tx.get(rs('disponibilites').where('uid', '==', uid)),
        tx.get(rs('engagements').where('uid', '==', uid)), tx.get(dans(a.fil.institutionId, 'members').doc(uid)),
      ]);
      if (profil.get('verifie') !== true) throw refus('affiliation', 'Réservé aux enseignants d\'un établissement.');
      if (offre && !['publiee', 'expiree'].includes(offre.get('statut'))) throw refus('offre-close', 'Cette offre n\'est plus ouverte.');
      const { genes: liste } = await conflits(tx, ctx, uid, p, profil.get('trajetMinutes') ?? 0);
      if (liste.length) throw occupeAilleurs(a.cote, liste);
      const { par: _par, statut: _statut, accords: _accords, creeLe: _creeLe, ...mission } = p;
      const deja = membre.get('statut') === 'actif' && ((membre.get('roles') ?? []) as string[]).includes('enseignant') && !membre.get('accesAu');
      const engagement = {
        ...mission, uid, enseignant: a.fil.enseignant, filId, offreId: a.fil.offreId, campusId: a.fil.campusId ?? '', statut: 'confirme', confirmeLe: ts(ctx.maintenant), libere: false,
        // Une affectation officielle reste à valider par l'établissement.
        rattachement: deja ? 'deja' : 'aValider', debut: ts(new Date(occurrences(segments(p as never), p.fuseau)[0].debut)),
      };
      tx.set(verrou(uid), { n: ((serrure.get('n') ?? 0) as number) + 1, le: ts(ctx.maintenant) });
      tx.create(rs('engagements').doc(pid), engagement);
      tx.update(ref, { statut: 'confirmee', 'accords.enseignant': true, 'accords.etablissement': true });
      noterEtat(tx, ctx, filId, a.cote, 'confirmee');
      poserMessage(tx, ctx, a, `${pid}-accord`, { type: 'systeme', cible: pid, detail: { evenement: 'proposition-confirmee' } });
      recalculer(tx, dispos.docs, [...engagements.docs.map((e) => e.data()), engagement], ctx.maintenant);
      if (offre?.get('statut') === 'publiee' && ['remplacement', 'ponctuelle'].includes(offre.get('type'))) clore(tx, offre.id, 'pourvue', ctx.maintenant);
      prevenirFil(tx, ctx, a.fil, filId, autre(a.cote), 'confirmation', `c:${pid}`, { etablissement: a.fil.etablissement });
      if (!deja) {
        prevenir(tx, ctx.maintenant, {
          cle: `${pid}:vacataire`, type: 'vacataire', lien: { ecran: 'engagement', id: pid, institutionId: a.fil.institutionId }, detail: { nom: a.fil.enseignant }, equipe: { institutionId: a.fil.institutionId, droit: 'membres.gerer' },
        });
      }
      return { engagementId: pid };
    });
  },
};

// ── Vie d'un engagement ──────────────────────────────────────────────────────

/** Engagement vu par l'une des deux parties, droits relus. */
async function partie(tx: FirebaseFirestore.Transaction | null, ctx: Ctx, engagementId: string) {
  const ref = rs('engagements').doc(engagementId);
  const e = (await (tx ? tx.get(ref) : ref.get())).data();
  if (!e) throw refus('introuvable', 'Cet engagement n\'existe plus.', 'not-found');
  return { ref, e, a: await participant(tx, ctx, e.filId) };
}

/**
 * Annuler ne remet pas le créneau en vente : l'enseignant décide s'il le propose
 * de nouveau.
 */
const annuler: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', motif: 'texte' } },
  async faire(ctx, d) {
    const eid = id(d, 'id'), motif = texte(d, 'motif', { max: 500 });
    await transaction(async (tx) => {
      const { ref, e, a } = await partie(tx, ctx, eid);
      if (e.statut === 'annule') return;
      tx.update(ref, { statut: 'annule', annuleLe: ts(ctx.maintenant), annulePar: a.cote, motif, libere: false });
      tx.set(verrou(e.uid), { le: ts(ctx.maintenant) }, { merge: true });
      poserMessage(tx, ctx, a, `${eid}-annulation`, { type: 'systeme', texte: motif, cible: eid, detail: { evenement: 'engagement-annule' } }, { propositionId: '' });
      noterEtat(tx, ctx, e.filId, a.cote, 'discussion');
      prevenirFil(tx, ctx, a.fil, e.filId, autre(a.cote), 'annulation', `a:${eid}`, { etablissement: a.fil.etablissement });
    });
  },
};

const liberer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) {
    const ref = rs('engagements').doc(id(d, 'id'));
    await transaction(async (tx) => {
      const [e, dispos, tous] = await Promise.all([tx.get(ref), tx.get(rs('disponibilites').where('uid', '==', ctx.uid)), tx.get(rs('engagements').where('uid', '==', ctx.uid))]);
      if (!e.exists || e.get('uid') !== ctx.uid) throw refus('introuvable', 'Cet engagement n\'existe plus.', 'not-found');
      if (e.get('statut') !== 'annule' || e.get('libere') === true) return;
      tx.update(ref, { libere: true });
      recalculer(tx, dispos.docs, tous.docs.map((x) => (x.id === ref.id ? { ...x.data(), libere: true } : x.data())), ctx.maintenant);
    });
  },
};

/** Brouillon d'offre urgente pour les séances restantes d'une mission annulée. */
const remplacer: Action = {
  acces: { etablissement: 'recrutement.publier' },
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) {
    exigerRecrutement(ctx);
    const eid = id(d, 'id'), ref = rs('offres').doc(idDe('remplacement', eid));
    await transaction(async (tx) => {
      const [e, deja] = await Promise.all([tx.get(rs('engagements').doc(eid)), tx.get(ref)]);
      if (e.get('institutionId') !== ctx.institutionId) throw refus('introuvable', 'Cet engagement n\'existe plus.', 'not-found');
      verifierCampus(ctx, e.get('campusId'));
      if (deja.exists) return;
      if (e.get('statut') !== 'annule') throw refus('engagement-actif', 'Annulez d\'abord cette mission.');
      const source = e.get('offreId') ? (await tx.get(rs('offres').doc(e.get('offreId')))).data() : undefined;
      const aujourdhui = ctx.maintenant.toISOString().slice(0, 10);
      const du = e.get('du') > aujourdhui ? e.get('du') : aujourdhui;
      if (du > e.get('au')) throw refus('periode-passee', 'Cette période est terminée. Modifiez les dates.');
      const vide = {
        disciplines: ['info'], niveaux: [], volumeTotal: 0, volumeHebdo: 0, ville: ctx.institution.ville ?? '', langues: [], pieces: [], remuneration: 0, uniteRemuneration: '', details: '', campusId: e.get('campusId') ?? '', campus: '',
      };
      const profil = source ? null : await tx.get(rs('profils').doc(e.get('uid')));
      tx.create(ref, {
        ...vide, ...(profil ? { disciplines: ((profil.get('disciplines') ?? []) as string[]).slice(0, 5) } : {}), ...source, type: 'remplacement', matiere: e.get('matiere'), modalite: e.get('modalite'), lieu: e.get('lieu'),
        du, au: e.get('au'), plages: e.get('plages'), exceptions: e.get('exceptions'), fuseau: e.get('fuseau'), flexible: false, reponseHeures: 24, limite: ts(plusJours(ctx.maintenant, 2)),
        institutionId: ctx.institutionId, etablissement: ctx.institution.nom, statut: 'brouillon', modele: false, version: 1, versionAlerte: 0, recruteurs: [ctx.uid], reponses: 0, creeLe: ts(ctx.maintenant), majLe: ts(ctx.maintenant), publieeLe: null, clotureLe: null,
      });
    });
    return { offreId: ref.id };
  },
};

// ── Rattachement comme vacataire ─────────────────────────────────────────────

/** Décision de l'administration de l'établissement, pas du recruteur. */
const valider: Action = {
  acces: { etablissement: 'membres.gerer' },
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', accepter: 'booleen' } },
  async faire(ctx, d) {
    const eid = id(d, 'id'), oui = booleen(d, 'accepter'), ref = rs('engagements').doc(eid);
    await transaction(async (tx) => {
      const e = (await tx.get(ref)).data();
      if (!e || e.institutionId !== ctx.institutionId) throw refus('introuvable', 'Cet engagement n\'existe plus.', 'not-found');
      verifierCampus(ctx, e.campusId);
      if (e.uid === ctx.uid) throw refus('soi-meme', 'Une autre personne doit valider.', 'permission-denied');
      const vers = oui ? 'invite' : 'refuse';
      if (e.rattachement === vers) return;
      if (!['aValider', 'refuse'].includes(e.rattachement) || e.statut !== 'confirme') throw refus('rattachement', 'Ce rattachement n\'est plus à valider.');
      tx.update(ref, { rattachement: vers });
      journalLocal(tx, ctx, oui ? 'vacataire.validation' : 'vacataire.refus', eid);
      if (oui) prevenir(tx, ctx.maintenant, { cle: `${eid}:invite`, type: 'vacataire', lien: { ecran: 'engagement', id: eid }, uids: [e.uid], detail: { etablissement: e.etablissement, invite: 1 } });
    });
  },
};

/** L'enseignant accepte l'accès, limité à la durée de la mission. */
const rejoindre: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) {
    const ref = rs('engagements').doc(id(d, 'id'));
    return transaction(async (tx) => {
      const e = (await tx.get(ref)).data();
      if (!e || e.uid !== ctx.uid) throw refus('introuvable', 'Cet engagement n\'existe plus.', 'not-found');
      if (e.rattachement === 'fait') return { institutionId: e.institutionId };
      if (e.rattachement !== 'invite' || e.statut !== 'confirme') throw refus('rattachement', 'Ce rattachement n\'est plus à valider.');
      const [membre, inst, u] = await tx.getAll(dans(e.institutionId, 'members').doc(ctx.uid), etab(e.institutionId), db.collection('users').doc(ctx.uid));
      rattacher(tx, ctx, membre, inst, { prenom: u.get('prenom') ?? '', nom: u.get('nom') ?? '' }, {
        roles: ['enseignant'], campus: e.campusId ? [e.campusId] : [], accesAu: ts(plusJours(new Date(`${e.au}T00:00:00Z`), 15)),
      });
      tx.update(ref, { rattachement: 'fait' });
      return { institutionId: e.institutionId };
    });
  },
};

// ── Heures effectuées ────────────────────────────────────────────────────────

const declarerHeures: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', date: 'texte', minutes: 'entier', note: 'texte?' } },
  async faire(ctx, d) {
    const jour = cleJour(d, 'date'), minutes = entier(d, 'minutes', 0, 1440), note = court(d, 'note', 200);
    await transaction(async (tx) => {
      const { ref, e, a } = await partie(tx, ctx, id(d, 'id'));
      if (a.cote !== 'enseignant') throw refus('etat', 'Cette action ne vous revient pas.', 'permission-denied');
      const seances = occurrences(segments(e as never), e.fuseau).filter((o) => o.cle === jour);
      if (!seances.length) throw refus('seance', 'Cette séance n\'est pas au planning ce jour-là.');
      if (seances[0].debut > ctx.maintenant.getTime()) throw refus('seance-avenir', 'Cette séance n\'a pas encore commencé.');
      const h = ref.collection('heures_vacation').doc(jour), avant = await tx.get(h);
      if (avant.get('valide') === true) throw refus('heures-validees', 'Ces heures sont déjà validées par la scolarité.');
      const prevues = Math.round(seances.reduce((s, o) => s + (o.fin - o.debut) / 60_000, 0));
      tx.set(h, { date: jour, mois: jour.slice(0, 7), minutes, prevues, note, valide: false, declareLe: ts(ctx.maintenant), corrections: avant.get('corrections') ?? [], engagementId: ref.id, institutionId: e.institutionId, uid: e.uid, enseignant: e.enseignant, matiere: e.matiere });
      // L'établissement voit ce qui l'attend sans recevoir un avis par séance.
      tx.update(ref, { heuresAValider: FieldValue.arrayUnion(jour) });
    });
  },
};

const validerHeures: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', date: 'texte', minutes: 'entier?', motif: 'texte?' } },
  async faire(ctx, d) {
    const jour = cleJour(d, 'date'), motif = court(d, 'motif', 300);
    await transaction(async (tx) => {
      const { ref, a } = await partie(tx, ctx, id(d, 'id'));
      if (a.cote !== 'etablissement') throw refus('etat', 'Cette action ne vous revient pas.', 'permission-denied');
      const h = ref.collection('heures_vacation').doc(jour), x = (await tx.get(h)).data();
      if (!x) throw refus('introuvable', 'Déclaration introuvable.', 'not-found');
      const minutes = d.minutes === undefined || d.minutes === null ? x.minutes as number : entier(d, 'minutes', 0, 1440), change = minutes !== x.minutes;
      if (change && !motif) throw refus('motif', 'Indiquez le motif de la correction.', 'invalid-argument');
      if (!change && x.valide) return;
      tx.update(h, { minutes, valide: true, valideePar: a.nom, valideeLe: ts(ctx.maintenant), ...(change ? { corrections: FieldValue.arrayUnion({ minutes: x.minutes, par: a.nom, motif, le: ts(ctx.maintenant) }) } : {}) });
      tx.update(ref, { heuresAValider: FieldValue.arrayRemove(jour) });
    });
  },
};

/** Relevé d'un mois : pour l'établissement ouvert, ou pour l'enseignant. */
const releve = async (champ: 'uid' | 'institutionId', valeur: string, mois: string) => {
  const s = await db.collectionGroup('heures_vacation').where(champ, '==', valeur).where('mois', '==', mois).limit(2000).get();
  return {
    lignes: s.docs.map((h) => serialiser({ ...h.data(), id: h.id })).sort((a, b) => ((a as DocumentData).date < (b as DocumentData).date ? -1 : 1)),
    minutesValidees: s.docs.filter((h) => h.get('valide')).reduce((n, h) => n + h.get('minutes'), 0), minutesEnAttente: s.docs.filter((h) => !h.get('valide')).reduce((n, h) => n + h.get('minutes'), 0),
  };
};
const mois = (d: Parameters<Action['faire']>[1]) => cleJour({ x: `${texte(d, 'mois', { max: 7 })}-01` }, 'x').slice(0, 7);
const releveEtablissement: Action = {
  acces: { etablissement: ['recrutement.repondre', 'recrutement.publier'] }, lecture: true,
  contrat: { version: 1, repetition: 'lecture', entree: { mois: 'texte' } },
  async faire(ctx, d) { exigerRecrutement(ctx); return releve('institutionId', ctx.institutionId, mois(d)); },
};
const releveEnseignant: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: { mois: 'texte' } },
  async faire(ctx, d) { await enseignant(ctx); return releve('uid', ctx.uid, mois(d)); },
};

// ── Tableau de bord ──────────────────────────────────────────────────────────

/** Besoins non couverts, délais et heures. Aucune comparaison entre personnes. */
const bord: Action = {
  acces: { etablissement: ['recrutement.consulter', 'recrutement.publier'] }, lecture: true,
  contrat: { version: 1, repetition: 'lecture', entree: {} },
  async faire(ctx) {
    exigerRecrutement(ctx);
    const chez = (c: string) => rs(c).where('institutionId', '==', ctx.institutionId);
    const m = ctx.maintenant.toISOString().slice(0, 7);
    const [offres, missions, attente, fils, h] = await Promise.all([
      chez('offres').where('statut', '==', 'publiee').limit(200).get(), chez('engagements').where('statut', '==', 'confirme').limit(300).get(),
      chez('candidatures').where('etat', 'in', ['envoyee', 'discussion', 'entretien', 'proposition']).count().get(), chez('fils').orderBy('creeLe', 'desc').limit(200).get(), releve('institutionId', ctx.institutionId, m),
    ]);
    const pourvues = new Set(missions.docs.map((x) => x.get('offreId')));
    const delais = fils.docs.filter((f) => f.get('origine') === 'enseignant' && f.get('reponduLe')).map((f) => (versDate(f.get('reponduLe'))!.getTime() - versDate(f.get('creeLe'))!.getTime()) / 3_600_000).sort((x, y) => x - y);
    const debut = Date.parse(`${m}-01T00:00:00Z`), fin = Date.UTC(+m.slice(0, 4), +m.slice(5), 1);
    const planifiees = missions.docs.reduce((n, x) => n + occurrences(segments(x.data() as never), x.get('fuseau'))
      .filter((o) => o.debut >= debut && o.debut < fin).reduce((k, o) => k + (o.fin - o.debut) / 60_000, 0), 0);
    return {
      nonCouvertes: offres.docs.filter((o) => !pourvues.has(o.id)).length, urgentes: offres.docs.filter((o) => o.get('type') === 'remplacement' && !pourvues.has(o.id)).length,
      candidaturesEnAttente: attente.data().count, delaiMedianHeures: delais.length ? Math.round(delais[Math.floor((delais.length - 1) / 2)] * 10) / 10 : null, sansReponse: fils.docs.filter((f) => f.get('origine') === 'enseignant' && !f.get('reponduLe') && f.get('statut') === 'ouvert').length,
      mois: m, minutesPlanifiees: Math.round(planifiees), minutesValidees: h.minutesValidees, minutesEnAttente: h.minutesEnAttente,
      rattachements: missions.docs.filter((x) => x.get('rattachement') === 'aValider').length,
    };
  },
};

export const actions: Record<string, Action> = {
  'fil.proposer': proposer, 'fil.verifier': verifier, 'fil.confirmer': confirmer, 'engagement.annuler': annuler, 'engagement.liberer': liberer, 'recrutement.remplacer': remplacer,
  'recrutement.vacataire': valider, 'engagement.rejoindre': rejoindre, 'engagement.heures': declarerHeures, 'engagement.heures.valider': validerHeures, 'recrutement.heures': releveEtablissement,
  'reseau.heures': releveEnseignant, 'recrutement.bord': bord,
};
