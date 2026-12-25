import { DocumentData, DocumentSnapshot, FieldValue, Transaction } from 'firebase-admin/firestore';
import {
  Action, Ctx, Donnees, booleen, choix, dans, date, db, droitsDe, entier, etab, id, journalLocal, limiter, membreActif, objets, plusJours, refus, serialiser, texte, textes, transaction, ts, versDate,
} from '../noyau';
import { deposer } from '../noyau/file';
import {
  Acteur, Cote, Lecteur, autre, boite, court, enseignant, equipe, exigerFilOuvert, exigerOuvert, exigerRecrutement, idDe, lireCle, participant, passe, peutRecruter, prevenir, prevenirFil, rs,
} from './modele';
import { etatOffre, idFil, mienne } from './offres';

// Discussions privées entre un enseignant et les recruteurs d'un établissement.
// Un fil n'ouvre l'accès à rien d'autre : ni classe, ni dossier, ni planning.

export type TypeMessage = 'texte' | 'systeme' | 'cv' | 'proposition' | 'entretien';
export const FINS = ['confirmee', 'refusee', 'retiree'];

/**
 * Ajoute un message et avance le compteur du fil. Une seule fois par fil et par
 * transaction. Le nom du message vient de la clé : un renvoi n'ajoute rien.
 */
export function poserMessage(tx: Transaction, ctx: Ctx, a: Pick<Acteur, 'cote' | 'fil' | 'ref' | 'nom'>, cle: string, m: { type: TypeMessage; texte?: string; cible?: string; detail?: DocumentData }, maj: DocumentData = {}) {
  const n = ((a.fil.messages ?? 0) as number) + 1;
  tx.set(a.ref.collection('messages').doc(cle), {
    n, de: ctx.uid, cote: a.cote, nom: a.nom, type: m.type, texte: m.texte ?? '', cible: m.cible ?? '', detail: m.detail ?? {}, le: ts(ctx.maintenant),
  });
  const premiere = a.cote === 'etablissement' && !a.fil.reponduLe && a.fil.origine === 'enseignant' ? { reponduLe: ts(ctx.maintenant) } : {};
  tx.set(a.ref, { messages: n, dernierLe: ts(ctx.maintenant), dernierDe: a.cote, dernierType: m.type, ...maj, ...premiere }, { merge: true });
  // Son propre message est déjà lu.
  tx.set(boite(ctx.uid, 'fils').doc(a.ref.id), { lus: n, luLe: ts(ctx.maintenant) }, { merge: true });
}

export const noterEtat = (tx: Transaction, ctx: Ctx, filId: string, cote: Cote, etat: string, plus: DocumentData = {}) =>
  tx.set(rs('candidatures').doc(filId), {
    etat, majLe: ts(ctx.maintenant), historique: FieldValue.arrayUnion({ etat, le: ts(ctx.maintenant), cote }), ...plus,
  }, { merge: true });

interface Ouverture { contexte: 'offre' | 'disponibilite'; contexteId: string; offreId: string; disponibiliteId: string; titre: string; campusId: string; uid: string; nom: string; institutionId: string; etablissement: string; recruteurs: string[] }
const nouveauFil = (ctx: Ctx, o: Ouverture, origine: Cote): DocumentData => ({
  contexte: o.contexte, contexteId: o.contexteId, offreId: o.offreId, disponibiliteId: o.disponibiliteId, titre: o.titre, campusId: o.campusId, enseignantId: o.uid, enseignant: o.nom,
  institutionId: o.institutionId, etablissement: o.etablissement, recruteurs: o.recruteurs, origine, statut: origine === 'enseignant' ? 'ouvert' : 'demande',
  messages: 0, creeLe: ts(ctx.maintenant), reponduLe: null, bloquePar: '', propositionId: '', vu: {},
});

/** Un blocage reste discret : même refus pour un contact fermé ou bloqué. */
const injoignable = () => refus('contact-impossible', 'Ce contact n\'est pas possible.');
async function verifierBlocage(tx: Transaction, uid: string, institutionId: string) {
  const [p, e] = await Promise.all([tx.get(rs('profils').doc(uid)), tx.get(rs('equipes').doc(institutionId))]);
  if ((p.get('bloques') ?? []).includes(institutionId) || (e.get('bloques') ?? []).includes(uid)) throw injoignable();
  return p;
}

/** Recruteurs d'une offre encore habilités ; l'appelant s'il n'en reste aucun. */
async function recruteursActifs(tx: Lecteur, institutionId: string, uids: string[], a: Date) {
  const m = await Promise.all(uids.map((u) => (tx ? tx.get(dans(institutionId, 'members').doc(u)) : dans(institutionId, 'members').doc(u).get())));
  return m.filter((x) => peutRecruter(x.data(), 'recrutement.repondre', a)).map((x) => x.id);
}

/** L'enseignant répond à une offre : question ou candidature. */
const repondre: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'cle', entree: { offreId: 'texte', message: 'texte', genre: 'texte?', cle: 'texte' } },
  async faire(ctx, d) {
    const { profil } = await enseignant(ctx);
    const offreId = id(d, 'offreId'), candidat = choix(d, 'genre', ['candidature', 'question'] as const, 'candidature') === 'candidature';
    const message = texte(d, 'message', { max: 2000 }), cle = lireCle(d);
    await limiter(`candidature:${ctx.uid}`, 30, 1440, ctx.maintenant);
    const offre = rs('offres').doc(offreId);
    return transaction(async (tx) => {
      const o = (await tx.get(offre)).data();
      if (!o || o.statut === 'brouillon') throw refus('introuvable', 'Cette offre n\'existe plus.', 'not-found');
      const ref = rs('fils').doc(idFil(offreId, ctx.uid, o.institutionId));
      const mid = idDe(cle, ctx.uid);
      const [f, c, deja, inst, agents] = await Promise.all([
        tx.get(ref), tx.get(rs('candidatures').doc(ref.id)), tx.get(ref.collection('messages').doc(mid)), tx.get(etab(o.institutionId)), recruteursActifs(tx, o.institutionId, o.recruteurs, ctx.maintenant),
      ]);
      await verifierBlocage(tx, ctx.uid, o.institutionId);
      if (deja.exists) return { filId: ref.id };
      if (etatOffre(o, ctx.maintenant) !== 'publiee' || inst.get('acces') !== 'complet' || inst.get('recrutement.actif') !== true) throw refus('offre-close', 'Cette offre n\'est plus ouverte.');
      if (['confirmee', 'refusee'].includes(c.get('etat'))) throw refus('candidature-close', 'Votre candidature à cette offre est terminée.');
      const dejaCandidat = c.get('candidat') === true && c.get('etat') !== 'retiree';
      if (candidat && dejaCandidat) return { filId: ref.id, deja: true };
      const base = nouveauFil(ctx, {
        contexte: 'offre', contexteId: offreId, offreId, disponibiliteId: '', titre: o.matiere, campusId: o.campusId, uid: ctx.uid, nom: profil.nom ?? '', institutionId: o.institutionId, etablissement: o.etablissement, recruteurs: agents,
      }, 'enseignant');
      const fil = f.data() ?? base;
      // Répondre vaut acceptation d'une demande de contact déjà reçue.
      poserMessage(tx, ctx, { cote: 'enseignant', fil, ref, nom: profil.nom ?? '' }, mid, { type: 'texte', texte: message }, { ...fil, statut: 'ouvert', messages: ((fil.messages ?? 0) as number) + 1, dernierLe: ts(ctx.maintenant), dernierDe: 'enseignant', dernierType: 'texte' });
      if (!c.exists || candidat || c.get('etat') === 'retiree') {
        noterEtat(tx, ctx, ref.id, 'enseignant', candidat ? 'envoyee' : 'discussion', {
          uid: ctx.uid, nom: profil.nom ?? '', institutionId: o.institutionId, offreId, titre: o.matiere, campusId: o.campusId, candidat, origine: fil.origine, creeLe: c.get('creeLe') ?? ts(ctx.maintenant), recruteurs: fil.recruteurs,
        });
        if (!c.exists) tx.update(offre, { reponses: FieldValue.increment(1) });
      }
      prevenirFil(tx, ctx, fil, ref.id, 'etablissement', candidat ? 'candidature' : 'message', candidat ? `candidature:${mid}` : `m:${mid}`, { n: ((fil.messages ?? 0) as number) + 1 });
      if (!agents.length) aAffecter(tx, ctx.maintenant, ref.id, fil, mid);
      return { filId: ref.id };
    });
  },
};
export const aAffecter = (tx: Transaction, maintenant: Date, filId: string, fil: DocumentData, cle: string) => prevenir(tx, maintenant, {
  cle: `${filId}:affecter:${cle}`, type: 'a-affecter', lien: { ecran: 'recrutement', id: filId, institutionId: fil.institutionId }, detail: { titre: fil.titre ?? '' },
  equipe: { institutionId: fil.institutionId, droit: 'recrutement.affecter' },
});

/** L'établissement écrit à un enseignant disponible, ou à un vacataire favori. */
const contacter: Action = {
  acces: { etablissement: 'recrutement.repondre' },
  contrat: { version: 1, repetition: 'cle', entree: { disponibiliteId: 'texte?', favoriId: 'texte?', offreId: 'texte?', message: 'texte', cle: 'texte' } },
  async faire(ctx, d) {
    await exigerOuvert();
    exigerRecrutement(ctx);
    const message = texte(d, 'message', { max: 2000 }), mid = idDe(lireCle(d), ctx.uid);
    const dispoId = d.disponibiliteId ? id(d, 'disponibiliteId') : '', favoriId = d.favoriId ? id(d, 'favoriId') : '', offreId = d.offreId ? id(d, 'offreId') : '';
    if (!dispoId === !favoriId) throw refus('invalide', 'Valeur invalide : disponibiliteId.', 'invalid-argument');
    await limiter(`contact:${ctx.institutionId}`, 100, 1440, ctx.maintenant);
    return transaction(async (tx) => {
      const [fiche, dispo, favori, offre] = await Promise.all([
        dispoId ? tx.get(equipe(ctx.institutionId).doc(dispoId)) : null, dispoId ? tx.get(rs('disponibilites').doc(dispoId)) : null,
        favoriId ? tx.get(equipe(ctx.institutionId, 'favoris').doc(favoriId)) : null, offreId ? tx.get(rs('offres').doc(offreId)) : null,
      ]);
      const o = offre ? mienne(ctx, offre) : null;
      if (o && etatOffre(o, ctx.maintenant) !== 'publiee') throw refus('offre-close', 'Cette offre n\'est plus ouverte.');
      if (dispoId && (!fiche!.exists || dispo!.get('statut') !== 'publiee' || passe(dispo!.get('expireLe'), ctx.maintenant))) throw refus('disponibilite-close', 'Cette disponibilité n\'est plus proposée.');
      if (favoriId && !favori!.exists) throw injoignable();
      const uid = (dispo?.get('uid') ?? favoriId) as string;
      const profil = await verifierBlocage(tx, uid, ctx.institutionId);
      if (profil.get('verifie') !== true || (favoriId && profil.get('favori') !== true)) throw injoignable();
      const contexteId = offreId || dispoId || `favori-${favoriId}`;
      const ref = rs('fils').doc(idFil(contexteId, uid, ctx.institutionId));
      const [f, c, deja] = await Promise.all([tx.get(ref), tx.get(rs('candidatures').doc(ref.id)), tx.get(ref.collection('messages').doc(mid))]);
      if (deja.exists) return { filId: ref.id };
      if (f.exists) {
        // Le fil existe : seul un recruteur qui y est affecté peut y écrire.
        if (!(f.get('recruteurs') as string[]).includes(ctx.uid)) throw refus('fil-suivi', 'Un collègue suit déjà cet échange. Demandez à y être affecté.');
        if (f.get('statut') !== 'ouvert') return { filId: ref.id, deja: true };
      }
      const titre = (o?.matiere ?? (dispo?.get('matieres') ?? [])[0] ?? '') as string;
      const fil = f.data() ?? nouveauFil(ctx, {
        contexte: offreId ? 'offre' : 'disponibilite', contexteId, offreId, disponibiliteId: dispoId, titre, campusId: o?.campusId ?? '', uid, nom: profil.get('nom') ?? '', institutionId: ctx.institutionId, etablissement: ctx.institution.nom, recruteurs: [ctx.uid],
      }, 'etablissement');
      const n = ((fil.messages ?? 0) as number) + 1;
      poserMessage(tx, ctx, { cote: 'etablissement', fil, ref, nom: nomAgent(ctx) }, mid, { type: 'texte', texte: message }, { ...fil, messages: n, dernierLe: ts(ctx.maintenant), dernierDe: 'etablissement', dernierType: 'texte' });
      if (!c.exists) {
        noterEtat(tx, ctx, ref.id, 'etablissement', 'discussion', {
          uid, nom: profil.get('nom') ?? '', institutionId: ctx.institutionId, offreId, titre, campusId: o?.campusId ?? '', candidat: false, origine: 'etablissement', creeLe: ts(ctx.maintenant), recruteurs: fil.recruteurs,
        });
      }
      prevenirFil(tx, ctx, fil, ref.id, 'enseignant', f.exists ? 'message' : 'contact', f.exists ? `m:${mid}` : 'contact', { etablissement: ctx.institution.nom, n });
      return { filId: ref.id };
    });
  },
};
const nomAgent = (ctx: Ctx) => `${ctx.membre.prenom ?? ''} ${ctx.membre.nom ?? ''}`.trim();

/** L'enseignant accepte ou décline un premier contact. */
const accepter: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', accepter: 'booleen' } },
  async faire(ctx, d) {
    const oui = booleen(d, 'accepter');
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, id(d, 'filId'));
      if (a.cote !== 'enseignant') throw refus('contact-attente', 'Seul l\'enseignant peut répondre à cette demande.', 'permission-denied');
      const vers = oui ? 'ouvert' : 'refuse';
      if (a.fil.statut === vers) return;
      if (a.fil.statut !== 'demande') throw refus('fil-ferme', 'Cette discussion est fermée.');
      const cle = `contact-${vers}`;
      poserMessage(tx, ctx, a, cle, { type: 'systeme', detail: { evenement: cle } }, { statut: vers });
      if (!oui) noterEtat(tx, ctx, a.ref.id, 'enseignant', 'retiree');
      prevenirFil(tx, ctx, a.fil, a.ref.id, 'etablissement', oui ? 'contact-accepte' : 'contact-refuse', cle);
    });
  },
};

const envoyer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'cle', entree: { filId: 'texte', texte: 'texte', cle: 'texte' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), contenu = texte(d, 'texte', { max: 2000 }), mid = idDe(lireCle(d), ctx.uid);
    await participant(null, ctx, filId);
    await limiter(`msg:${ctx.uid}`, 60, 10, ctx.maintenant);
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, filId);
      if ((await tx.get(a.ref.collection('messages').doc(mid))).exists) return;
      const cand = await tx.get(rs('candidatures').doc(filId));
      exigerFilOuvert(a.fil);
      poserMessage(tx, ctx, a, mid, { type: 'texte', texte: contenu });
      // Une candidature à laquelle l'établissement répond passe « en discussion ».
      if (a.cote === 'etablissement' && cand.get('etat') === 'envoyee') noterEtat(tx, ctx, filId, a.cote, 'discussion');
      prevenirFil(tx, ctx, a.fil, filId, autre(a.cote), 'message', `m:${mid}`, { etablissement: a.fil.etablissement, n: a.fil.messages + 1 });
    });
    return { id: mid };
  },
};

/** Lu jusqu'ici. L'autre côté ne le voit que si la personne l'a permis. */
const lu: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', n: 'entier' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), a = await participant(null, ctx, filId);
    const n = Math.min(entier(d, 'n', 0, 10_000_000), a.fil.messages);
    const ref = boite(ctx.uid, 'fils').doc(filId), avis = boite(ctx.uid).doc(`message-${filId}`);
    const [mien, notif] = await Promise.all([ref.get(), avis.get()]);
    if ((mien.get('lus') ?? 0) >= n && (!notif.exists || notif.get('lu') === true)) return;
    const lot = db.batch();
    lot.set(ref, { lus: n, luLe: ts(ctx.maintenant) }, { merge: true });
    if (notif.exists && (notif.get('detail.n') ?? 0) <= n) lot.update(avis, { lu: true });
    const accuses = a.cote === 'enseignant' ? (await rs('profils').doc(ctx.uid).get()).get('accuses') === true : a.institution.recrutement?.accuses === true;
    if (accuses) lot.update(a.ref, { [`vu.${a.cote}`]: n });
    await lot.commit();
  },
};

/** Suite donnée par une personne : jamais calculée, jamais automatique. */
const changerEtat: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', etat: 'texte', message: 'texte?' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), vers = choix(d, 'etat', ['discussion', 'refusee', 'retiree'] as const), message = court(d, 'message', 1000);
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, filId);
      if ((vers === 'retiree') !== (a.cote === 'enseignant')) throw refus('etat', 'Cette action ne vous revient pas.', 'permission-denied');
      const c = await tx.get(rs('candidatures').doc(filId));
      const partages = vers === 'discussion' ? null : await tx.get(rs('partages').where('filId', '==', filId).where('statut', '==', 'actif'));
      if (c.get('etat') === vers) return;
      if (FINS.includes(c.get('etat'))) throw refus('candidature-close', 'Cette candidature est terminée.');
      const cle = `etat-${vers}-${a.fil.messages}`;
      poserMessage(tx, ctx, a, cle, { type: 'systeme', texte: message, detail: { evenement: `etat-${vers}` } }, vers === 'discussion' ? {} : { statut: 'clos' });
      noterEtat(tx, ctx, filId, a.cote, vers);
      partages?.docs.forEach((p) => tx.update(p.ref, { statut: 'revoque', revoqueLe: ts(ctx.maintenant), motif: vers }));
      prevenirFil(tx, ctx, a.fil, filId, autre(a.cote), 'etat', cle, { etat: vers });
    });
  },
};

const bloquer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', bloquer: 'booleen' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), oui = booleen(d, 'bloquer');
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, filId);
      const partages = await tx.get(rs('partages').where('filId', '==', filId).where('statut', '==', 'actif'));
      if (a.fil.bloquePar && a.fil.bloquePar !== a.cote) throw refus('fil-ferme', 'Cette discussion est fermée.');
      if (oui === !!a.fil.bloquePar) return;
      const [ref, valeur] = a.cote === 'enseignant' ? [rs('profils').doc(ctx.uid), a.fil.institutionId] : [rs('equipes').doc(a.fil.institutionId), a.fil.enseignantId];
      tx.set(ref, { bloques: oui ? FieldValue.arrayUnion(valeur) : FieldValue.arrayRemove(valeur) }, { merge: true });
      tx.update(a.ref, { bloquePar: oui ? a.cote : '', statut: oui ? 'bloque' : 'ouvert' });
      if (oui) partages.docs.forEach((p) => tx.update(p.ref, { statut: 'revoque', revoqueLe: ts(ctx.maintenant), motif: 'blocage' }));
    });
  },
};

/** L'équipe UniTrack reçoit le motif et l'établissement, pas la conversation. */
const signaler: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', motif: 'texte' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), motif = choix(d, 'motif', ['harcelement', 'faux-profil', 'demande-argent', 'autre'] as const);
    const a = await participant(null, ctx, filId);
    await rs('signalements').doc(idDe('signalement', filId, a.cote)).set({
      motif, parCote: a.cote, institutionId: a.fil.institutionId, etablissement: a.fil.etablissement, le: ts(ctx.maintenant), statut: 'ouvert',
    });
  },
};

// ── Affectation ──────────────────────────────────────────────────────────────

/** Personnes que l'on peut affecter, avec leur périmètre de campus. */
const recruteurs: Action = {
  acces: { etablissement: ['recrutement.affecter', 'recrutement.publier'] }, lecture: true,
  contrat: { version: 1, repetition: 'lecture', entree: {} },
  async faire(ctx) {
    return { recruteurs: (await agents(ctx.institutionId, 'recrutement.repondre', ctx.maintenant)).map((m) => ({ uid: m.id, nom: `${m.get('prenom')} ${m.get('nom')}`.trim(), campus: m.get('campus') ?? [] })) };
  },
};
/** Agents habilités d'un établissement, par rôle ou par droit individuel. */
export async function agents(institutionId: string, droit: string, a: Date): Promise<DocumentSnapshot[]> {
  const col = dans(institutionId, 'members');
  const [parRole, parDroit] = await Promise.all([
    col.where('roles', 'array-contains-any', ['recruteur', 'administrateur']).limit(200).get(), col.where('droits', 'array-contains', droit).limit(200).get(),
  ]);
  const tous = new Map([...parRole.docs, ...parDroit.docs].map((m) => [m.id, m]));
  return [...tous.values()].filter((m) => peutRecruter(m.data(), droit, a));
}

const affecter: Action = {
  acces: { etablissement: 'recrutement.affecter' },
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte?', offreId: 'texte?', recruteurs: 'textes' } },
  async faire(ctx, d) {
    exigerRecrutement(ctx);
    const uids = textes(d, 'recruteurs', 10);
    if (!uids.length) throw refus('recruteurs', 'Choisissez au moins une personne.', 'invalid-argument');
    const ref = d.filId ? rs('fils').doc(id(d, 'filId')) : rs('offres').doc(id(d, 'offreId'));
    await transaction(async (tx) => {
      const x = mienne(ctx, await tx.get(ref));
      const avant = x.recruteurs as string[];
      // Nul ne s'ouvre lui-même une conversation : une autre personne l'affecte.
      if (uids.includes(ctx.uid) && !avant.includes(ctx.uid)) throw refus('soi-meme', 'Une autre personne doit vous affecter.', 'permission-denied');
      const membres = await Promise.all(uids.map((u) => tx.get(dans(ctx.institutionId, 'members').doc(u))));
      for (const m of membres) {
        if (!peutRecruter(m.data(), 'recrutement.repondre', ctx.maintenant)) throw refus('recruteurs', 'Cette personne n\'est pas habilitée à recruter.', 'invalid-argument');
        const campus = (m.get('campus') ?? []) as string[];
        if (campus.length && !campus.includes(x.campusId ?? '')) throw refus('campus', 'Ce campus est en dehors de son périmètre.');
      }
      if (JSON.stringify([...avant].sort()) === JSON.stringify([...uids].sort())) return;
      tx.update(ref, { recruteurs: uids });
      if (d.filId) {
        const nouveaux = uids.filter((u) => !avant.includes(u));
        tx.set(rs('candidatures').doc(ref.id), { recruteurs: uids }, { merge: true });
        // L'enseignant sait qu'une autre personne lit désormais l'échange.
        const n = x.messages + 1;
        tx.set(ref.collection('messages').doc(`affectation-${n}`), { n, de: '', cote: 'etablissement', nom: x.etablissement, type: 'systeme', texte: '', cible: '', detail: { evenement: 'affectation' }, le: ts(ctx.maintenant) });
        tx.update(ref, { messages: n, dernierLe: ts(ctx.maintenant), dernierDe: 'etablissement', dernierType: 'systeme' });
        if (nouveaux.length) prevenir(tx, ctx.maintenant, { cle: `${ref.id}:affecte:${n}`, type: 'a-affecter', lien: { ecran: 'fil', id: ref.id, institutionId: ctx.institutionId }, uids: nouveaux, detail: { titre: x.titre, affecte: 1 } });
      }
      journalLocal(tx, ctx, 'recrutement.affectation', ref.id, { recruteurs: uids.length });
    });
  },
};

// ── Entretiens ───────────────────────────────────────────────────────────────

const lireLien = (d: Donnees) => {
  const l = court(d, 'lien', 300);
  if (l && !/^https:\/\/[^\s]+$/.test(l)) throw refus('lien', 'Le lien doit commencer par https://.', 'invalid-argument');
  return l;
};
const proposerEntretien: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'cle', entree: { filId: 'texte', cle: 'texte', creneaux: 'objets', lieu: 'texte?', lien: 'texte?', message: 'texte?' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), eid = idDe(lireCle(d), ctx.uid);
    const creneaux = objets(d, 'creneaux', 3).map((c) => ({ debut: date(c, 'debut'), minutes: entier(c, 'minutes', 10, 240, 30) }));
    if (!creneaux.length || creneaux.some((c) => c.debut <= ctx.maintenant || c.debut > plusJours(ctx.maintenant, 180))) throw refus('echeance', 'Choisissez une date à venir, dans l\'année.', 'invalid-argument');
    const lieu = court(d, 'lieu', 160), lien = lireLien(d), message = court(d, 'message', 600);
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, filId);
      const ref = a.ref.collection('entretiens').doc(eid);
      const [deja, ouverts, c] = await Promise.all([tx.get(ref), tx.get(a.ref.collection('entretiens').where('statut', '==', 'propose')), tx.get(rs('candidatures').doc(filId))]);
      if (deja.exists) return;
      exigerFilOuvert(a.fil);
      // Une nouvelle proposition remplace la précédente : c'est la contre-offre.
      ouverts.docs.forEach((x) => tx.update(x.ref, { statut: 'remplace' }));
      tx.create(ref, { par: a.cote, creneaux: creneaux.map((x) => ({ debut: ts(x.debut), minutes: x.minutes })), lieu, lien, statut: 'propose', choisi: null, creeLe: ts(ctx.maintenant) });
      poserMessage(tx, ctx, a, eid, { type: 'entretien', texte: message, cible: eid });
      if (!FINS.includes(c.get('etat')) && c.get('etat') !== 'proposition') noterEtat(tx, ctx, filId, a.cote, 'entretien');
      prevenirFil(tx, ctx, a.fil, filId, autre(a.cote), 'entretien', `e:${eid}`);
    });
    return { id: eid };
  },
};

const repondreEntretien: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'refusee', entree: { filId: 'texte', entretienId: 'texte', choix: 'entier?', annuler: 'booleen?' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), eid = id(d, 'entretienId'), annule = booleen(d, 'annuler');
    await transaction(async (tx) => {
      const a = await participant(tx, ctx, filId), ref = a.ref.collection('entretiens').doc(eid);
      const e = (await tx.get(ref)).data();
      if (!e || !['propose', 'accepte'].includes(e.statut) || (!annule && e.statut !== 'propose')) throw refus('entretien-clos', 'Cet entretien n\'attend plus de réponse.');
      if (annule) tx.update(ref, { statut: 'annule' });
      else {
        if (e.par === a.cote) throw refus('entretien-clos', 'C\'est à l\'autre personne de choisir.');
        const c = (e.creneaux as DocumentData[])[entier(d, 'choix', 0, 2)];
        const debut = versDate(c?.debut);
        if (!debut || debut <= ctx.maintenant) throw refus('echeance', 'Ce créneau est passé.', 'invalid-argument');
        tx.update(ref, { statut: 'accepte', choisi: c });
        const rappel = new Date(debut.getTime() - 2 * 3_600_000);
        if (rappel > ctx.maintenant) deposer(tx, 'reseau.entretien', eid, { filId, entretienId: eid }, ctx.maintenant, rappel);
      }
      const evenement = annule ? 'entretien-annule' : 'entretien-accepte';
      poserMessage(tx, ctx, a, `${eid}-${evenement}`, { type: 'systeme', cible: eid, detail: { evenement } });
      prevenirFil(tx, ctx, a.fil, filId, autre(a.cote), 'entretien', `${eid}:${evenement}`);
    });
  },
};

/** Notes internes de l'établissement. L'enseignant n'y a jamais accès. */
const compteRendu: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', texte: 'texte?' } },
  async faire(ctx, d) {
    const a = await participant(null, ctx, id(d, 'filId'));
    if (a.cote !== 'etablissement') throw refus('etat', 'Cette action ne vous revient pas.', 'permission-denied');
    await a.ref.collection('internes').doc('compteRendu').set({ texte: court(d, 'texte', 5000), par: a.nom, majLe: ts(ctx.maintenant) });
  },
};

// ── Favoris ──────────────────────────────────────────────────────────────────

const favori: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { filId: 'texte', actif: 'booleen' } },
  async faire(ctx, d) {
    const a = await participant(null, ctx, id(d, 'filId'));
    if (a.cote !== 'etablissement') throw refus('etat', 'Cette action ne vous revient pas.', 'permission-denied');
    const ref = equipe(a.fil.institutionId, 'favoris').doc(a.fil.enseignantId);
    if (!booleen(d, 'actif')) return void await ref.delete();
    const p = await rs('profils').doc(a.fil.enseignantId).get();
    if (p.get('favori') !== true) throw refus('favori', 'Cet enseignant n\'a pas accepté d\'être gardé en favori.');
    await ref.set({ nom: a.fil.enseignant, disciplines: p.get('disciplines') ?? [], ville: p.get('ville') ?? '', le: ts(ctx.maintenant) });
  },
};

/** Détail d'un fil et de son contexte, à jour même depuis une ancienne alerte. */
const lireFil: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: { filId: 'texte' } },
  async faire(ctx, d) {
    const filId = id(d, 'filId'), a = await participant(null, ctx, filId);
    const [c, o, p, note, fav] = await Promise.all([
      rs('candidatures').doc(filId).get(), a.fil.offreId ? rs('offres').doc(a.fil.offreId).get() : null, a.cote === 'etablissement' ? rs('profils').doc(a.fil.enseignantId).get() : null,
      a.cote === 'etablissement' ? a.ref.collection('internes').doc('compteRendu').get() : null, a.cote === 'etablissement' ? equipe(a.fil.institutionId, 'favoris').doc(a.fil.enseignantId).get() : null,
    ]);
    const m = a.cote === 'etablissement' ? (await dans(a.fil.institutionId, 'members').doc(ctx.uid).get()).data() : undefined;
    return {
      cote: a.cote, etat: c.get('etat') ?? '', offre: o?.exists ? serialiser({ id: o.id, statut: etatOffre(o.data()!, ctx.maintenant), matiere: o.get('matiere'), du: o.get('du'), au: o.get('au'), plages: o.get('plages'), exceptions: o.get('exceptions'), modalite: o.get('modalite'), lieu: o.get('lieu'), fuseau: o.get('fuseau'), type: o.get('type') }) : null,
      fuseau: a.institution.calendrier?.fuseau ?? 'Africa/Nouakchott', favoriPossible: p?.get('favori') === true, favori: fav?.exists === true, compteRendu: note?.get('texte') ?? '',
      peutLireCv: m ? membreActif(m, ctx.maintenant) && droitsDe(m).has('recrutement.cv') : true,
    };
  },
};

export const actions: Record<string, Action> = {
  'reseau.repondre': repondre, 'recrutement.contacter': contacter, 'recrutement.recruteurs': recruteurs, 'recrutement.affecter': affecter,
  'fil.lire': lireFil, 'fil.accepter': accepter, 'fil.envoyer': envoyer, 'fil.lu': lu, 'fil.etat': changerEtat, 'fil.bloquer': bloquer, 'fil.signaler': signaler,
  'fil.entretien': proposerEntretien, 'fil.entretien.repondre': repondreEntretien, 'fil.compteRendu': compteRendu, 'fil.favori': favori,
};
