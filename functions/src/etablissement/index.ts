import { DocumentData, DocumentSnapshot, Timestamp, Transaction } from 'firebase-admin/firestore';
import { inviter } from './activation';
import { ciblesDe, inscrire, promoDe } from './inscriptions';
import {
  Action, Ctx, Donnees, ROLES, TOUS_DROITS, booleen, choix, dans, date, db, email, empreinte, entier, etab, exiger,
  id, interdit, journaliser, journalLocal, limiter, membreActif, objets, pf, plusJours, refus, texte, textes,
  transaction, ts, verifierCampus, versDate, fuseau, serialiser,
} from '../noyau';
import { cleJour } from '../noyau/plages';
import { indexer } from '../noyau/recherche';

const JOUR_MOIS = /^(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/;
/** Rôles qui donnent accès aux données des autres : direction seulement. */
const PRIVILEGIES = ['administrateur', 'direction', 'scolarite', 'finances', 'pedagogie', 'recruteur'];

const jourMois = (d: Donnees, champ: string) => {
  const v = texte(d, champ, { max: 5 });
  if (!JOUR_MOIS.test(v)) throw refus('date', 'Date attendue au format MM-JJ.', 'invalid-argument');
  return v;
};

// ── Réglages ─────────────────────────────────────────────────────────────────

const parametres: Action = {
  acces: { etablissement: 'parametres.gerer' },
  async faire(ctx, d) {
    const c = (d.calendrier ?? {}) as Donnees;
    const jours = (Array.isArray(c.joursOuvres) ? c.joursOuvres : []).filter((j) => Number.isInteger(j) && (j as number) >= 0 && (j as number) <= 6);
    const semestres = objets(c, 'semestres', 6).map((s) => ({ code: id(s, 'code'), debut: jourMois(s, 'debut'), fin: jourMois(s, 'fin') }));
    if (!jours.length || !semestres.length) throw refus('calendrier', 'Indiquez au moins un jour ouvré et un semestre.', 'invalid-argument');
    const feries = objets(c, 'feries', 100).map((f) => ({ date: cleJour(f, 'date'), nom: texte(f, 'nom', { max: 80, facultatif: true }) }));
    // Une application plus ancienne n'envoie pas ce champ : il est conservé.
    const suspensions = c.suspensions === undefined ? ctx.institution.calendrier?.suspensions ?? [] : objets(c, 'suspensions', 20).map((s) => {
      const p = { du: cleJour(s, 'du'), au: cleJour(s, 'au'), nom: texte(s, 'nom', { max: 80 }) };
      if (p.au < p.du) throw refus('periode', 'Le dernier jour doit suivre le premier.', 'invalid-argument');
      return p;
    });
    const maj = {
      langue: choix(d, 'langue', ['fr', 'ar', 'en'] as const, 'fr'), ville: texte(d, 'ville', { max: 80, facultatif: true }),
      inscriptionEtudiants: choix(d, 'inscriptionEtudiants', ['validation', 'directe'] as const, 'validation'),
      calendrier: { fuseau: fuseau(c), joursOuvres: [...new Set(jours)].sort(), debutAnnee: jourMois(c, 'debutAnnee'), semestres, feries, suspensions,
        trajetMinutes: c.trajetMinutes === undefined ? ctx.institution.calendrier?.trajetMinutes ?? 0 : entier(c, 'trajetMinutes', 0, 240),
      },
    };
    const lot = db.batch();
    lot.update(etab(ctx.institutionId), maj);
    journalLocal(lot, ctx, 'parametres', ctx.institutionId);
    await lot.commit();
  },
};

/** Module facultatif, éteint par défaut, sans lien avec les revenus d'UniTrack. */
const activerFrais: Action = {
  acces: { etablissement: 'parametres.gerer' },
  async faire(ctx, d) {
    const actif = booleen(d, 'actif');
    if (actif && !(ctx.institution.modules ?? []).includes('finances')) {
      throw refus('module', 'Le module de gestion des frais n\'est pas compris dans votre contrat.');
    }
    const lot = db.batch();
    lot.update(etab(ctx.institutionId), { fraisActifs: actif });
    journalLocal(lot, ctx, 'module.frais', ctx.institutionId, { actif });
    await lot.commit();
  },
};

const structure: Action = {
  acces: { etablissement: 'structure.gerer' },
  async faire(ctx, d) {
    const type = choix(d, 'type', ['campus', 'faculte', 'departement', 'salle'] as const);
    const col = dans(ctx.institutionId, 'structures');
    const ref = d.id ? col.doc(id(d, 'id')) : col.doc();
    const parentId = d.parentId ? id(d, 'parentId') : '';
    verifierCampus(ctx, type === 'campus' ? ref.id : (d.campusId as string | undefined) ?? (type === 'salle' ? parentId : undefined));
    await transaction(async (tx) => {
      const actuel = await tx.get(ref);
      if (type === 'campus' && !actuel.exists) {
        const n = (await tx.get(col.where('type', '==', 'campus'))).size;
        if (n + 1 > (ctx.institution.quotas?.campus ?? 1)) throw refus('quota-campus', 'Votre contrat ne permet pas un campus de plus.', 'resource-exhausted');
      }
      tx.set(ref, { type, nom: texte(d, 'nom', { max: 120 }), parentId, places: entier(d, 'places', 0, 10000, 0), active: booleen(d, 'active', true) });
      journalLocal(tx, ctx, `structure.${type}`, ref.id);
    });
    return { id: ref.id };
  },
};

const filiere: Action = {
  acces: { etablissement: 'structure.gerer' },
  async faire(ctx, d) {
    const code = texte(d, 'code', { max: 12 }).toUpperCase();
    // « _ » sépare la filière du niveau dans l'identifiant d'une promotion.
    if (!/^[A-Z0-9-]+$/.test(code)) throw refus('code-filiere', 'Le code n\'accepte que des lettres, des chiffres et des tirets.', 'invalid-argument');
    const niveaux = textes(d, 'niveaux', 12).map((n) => n.trim().toUpperCase());
    if (!niveaux.length || niveaux.some((n) => !/^[A-Z0-9]{1,6}$/.test(n))) throw refus('niveaux', 'Indiquez des niveaux, par exemple L1 ou M2.', 'invalid-argument');
    const campusId = d.campusId ? id(d, 'campusId') : '';
    verifierCampus(ctx, campusId);
    const lot = db.batch();
    lot.set(dans(ctx.institutionId, 'filieres').doc(code), {
      code, nom: texte(d, 'nom', { max: 120 }), niveaux, campusId, departementId: d.departementId ? id(d, 'departementId') : '', active: booleen(d, 'active', true),
    });
    journalLocal(lot, ctx, 'filiere', code, { niveaux });
    await lot.commit();
  },
};

/** Promotion ouverte dans CET établissement : un code seul ne prouve rien. */
export async function verifierPromo(institutionId: string, f: string, n: string): Promise<DocumentData> {
  const doc = await dans(institutionId, 'filieres').doc(f || '_').get();
  if (!doc.exists || doc.get('active') === false || !(doc.get('niveaux') as string[]).includes(n)) {
    throw refus('promotion', 'Cette promotion n\'existe pas dans l\'établissement.', 'invalid-argument');
  }
  return doc.data()!;
}

// ── Membres ──────────────────────────────────────────────────────────────────

const lireRoles = (d: Donnees) => {
  const roles = textes(d, 'roles', 7);
  if (!roles.length || roles.some((r) => !ROLES.includes(r))) throw refus('roles', 'Rôle inconnu.', 'invalid-argument');
  return roles;
};
const lireDroits = (d: Donnees) => textes(d, 'droits', 40).filter((x) => TOUS_DROITS.has(x));

const inviterMembre: Action = {
  acces: { etablissement: 'membres.gerer' }, recente: true,
  async faire(ctx, d) {
    const roles = lireRoles(d);
    if (roles.includes('etudiant')) throw refus('roles', 'Inscrivez les étudiants depuis la liste des étudiants.', 'invalid-argument');
    await transaction(async (tx) => {
      inviter(tx, ctx, ctx.institutionId, ctx.institution.nom, {
        email: email(d), roles, prenom: texte(d, 'prenom', { max: 100, facultatif: true }), nom: texte(d, 'nom', { max: 100, facultatif: true }),
        campus: textes(d, 'campus'), droits: lireDroits(d),
      });
      journalLocal(tx, ctx, 'membre.invitation', email(d), { roles });
    });
  },
};

const infoInvitation: Action = {
  acces: 'public',
  async faire(ctx, d) {
    await limiter(`invitation:${ctx.origine}`, 60, 10, ctx.maintenant);
    const i = await pf('invitations').doc(empreinte(texte(d, 'jeton'))).get();
    verifierInvitation(ctx, i.data());
    return { etablissement: i.get('etablissement'), email: i.get('email'), roles: i.get('roles'), prenom: i.get('prenom') ?? '', nom: i.get('nom') ?? '' };
  },
};

function verifierInvitation(ctx: Ctx, i: DocumentData | undefined): asserts i is DocumentData {
  if (!i || i.statut !== 'enAttente') throw refus('invitation', 'Cette invitation n\'est plus valable.', 'not-found');
  if (versDate(i.expireLe)! <= ctx.maintenant) throw refus('invitation-expiree', 'Cette invitation a expiré. Demandez-en une nouvelle.');
}

/**
 * Accès d'enseignant vacataire, borné dans le temps. Une appartenance durable
 * n'est jamais raccourcie ; un accès expiré est rouvert sans ses anciens rôles.
 */
export function rattacher(tx: Transaction, ctx: Ctx, membre: DocumentSnapshot, inst: DocumentSnapshot, identite: { prenom: string; nom: string }, i: { roles: string[]; campus: string[]; accesAu: Timestamp }) {
  const m = membre.data();
  if (m?.statut === 'suspendu') throw refus('membre-suspendu', 'Votre accès à cet établissement est suspendu.', 'permission-denied');
  if (inst.get('acces') !== 'complet') throw refus('espace-ferme', 'Cet espace est fermé. Contactez votre administration.');
  const actif = membreActif(m, ctx.maintenant), durable = actif && !versDate(m.accesAu);
  const fin = actif && !durable && versDate(m.accesAu)! > i.accesAu.toDate() ? m.accesAu : i.accesAu;
  tx.set(membre.ref, indexer('members', {
    uid: ctx.uid, promoId: '', filiere: '', niveau: '', groupe: '', campusId: '', matricule: '', classes: [], cibles: [], createdAt: ts(ctx.maintenant), ...m,
    email: ctx.email, emailVerifie: ctx.emailVerifie, etablissement: inst.get('nom'), prenom: identite.prenom || m?.prenom || '', nom: identite.nom || m?.nom || '', statut: 'actif',
    roles: [...new Set([...(actif ? m.roles : []), ...i.roles])], droits: actif ? m.droits ?? [] : [], campus: actif ? m.campus ?? [] : i.campus, accesDu: actif ? m.accesDu ?? null : null, accesAu: durable ? null : fin,
  }));
}

const nomDe = async (ctx: Ctx, tx: Transaction) => {
  const u = (await tx.get(db.collection('users').doc(ctx.uid))).data();
  return { prenom: (u?.prenom as string) ?? '', nom: (u?.nom as string) ?? '' };
};

/** Le lien n'ouvre l'accès qu'au compte dont l'adresse a été invitée. */
const accepter: Action = {
  acces: 'connecte',
  async faire(ctx, d) {
    const ref = pf('invitations').doc(empreinte(texte(d, 'jeton')));
    return transaction(async (tx) => {
      const i = (await tx.get(ref)).data();
      if (i?.statut === 'acceptee' && i.uid === ctx.uid) return { institutionId: i.institutionId, roles: i.roles };
      verifierInvitation(ctx, i);
      if (i.email !== ctx.email.toLowerCase()) throw refus('invitation-autre', 'Cette invitation est destinée à une autre adresse email.', 'permission-denied');
      const [membre, inst] = await tx.getAll(dans(i.institutionId, 'members').doc(ctx.uid), etab(i.institutionId));
      const identite = await nomDe(ctx, tx);
      const m = membre.data();
      if (m?.statut === 'suspendu') throw refus('membre-suspendu', 'Votre accès à cet établissement est suspendu.', 'permission-denied');
      const p = i.promotion as DocumentData | undefined;
      const promoId = p ? promoDe(p.filiere, p.niveau) : m?.promoId ?? '';
      const roles = [...new Set([...(m?.statut === 'actif' ? m.roles : []), ...i.roles])];
      tx.set(membre.ref, indexer('members', {
        ...m, uid: ctx.uid, email: ctx.email, emailVerifie: ctx.emailVerifie, etablissement: inst.get('nom'), prenom: identite.prenom || i.prenom || '', nom: identite.nom || i.nom || '', roles, statut: 'actif',
        droits: [...new Set([...(m?.droits ?? []), ...(i.droits ?? [])])], campus: i.campus ?? m?.campus ?? [], classes: m?.classes ?? [],
        cibles: ciblesDe(promoId, m?.classes ?? []), promoId, filiere: p?.filiere ?? m?.filiere ?? '', niveau: p?.niveau ?? m?.niveau ?? '',
        groupe: p?.groupe ?? m?.groupe ?? '', campusId: p?.campusId ?? m?.campusId ?? '', matricule: i.inscriptionId ?? m?.matricule ?? '',
        createdAt: m?.createdAt ?? ts(ctx.maintenant),
      }));
      if (i.inscriptionId) tx.update(dans(i.institutionId, 'inscriptions').doc(i.inscriptionId), { uid: ctx.uid });
      tx.update(ref, { statut: 'acceptee', uid: ctx.uid, accepteeLe: ts(ctx.maintenant) });
      if (i.roles.includes('administrateur')) journaliser(tx, ctx, 'responsable.arrivee', ctx.uid, {}, i.institutionId);
      return { institutionId: i.institutionId, etablissement: inst.get('nom'), roles };
    });
  },
};

const parCode: Action = {
  acces: 'public',
  async faire(ctx, d) {
    await limiter(`code:${ctx.origine}`, 60, 10, ctx.maintenant);
    const inst = await trouver(d);
    const f = await dans(inst.id, 'filieres').where('active', '==', true).get();
    return { nom: inst.get('nom'), ville: inst.get('ville') ?? '', filieres: f.docs.map((x) => ({ code: x.id, nom: x.get('nom'), niveaux: x.get('niveaux') })) };
  },
};

async function trouver(d: Donnees) {
  const c = texte(d, 'code', { max: 20 }).toUpperCase().replace(/[\s-]/g, '');
  const lien = /^[A-Z0-9]+$/.test(c) ? await pf('codes').doc(c).get() : null;
  const inst = lien?.exists ? await etab(lien.get('institutionId')).get() : null;
  if (!inst?.exists || inst.get('acces') !== 'complet') throw refus('code-etablissement', 'Aucun établissement ouvert ne correspond à ce code.', 'not-found');
  return inst;
}

/** Demande d'accès : étudiant ou enseignant. La direction s'ajoute sur invitation. */
const demanderAdhesion: Action = {
  acces: 'connecte',
  async faire(ctx, d) {
    await limiter(`adhesion:${ctx.uid}`, 10, 60, ctx.maintenant);
    const inst = await trouver(d);
    const role = choix(d, 'role', ['etudiant', 'enseignant'] as const);
    const f = role === 'etudiant' ? texte(d, 'filiere', { max: 12 }) : '', n = role === 'etudiant' ? texte(d, 'niveau', { max: 6 }) : '';
    const offre = role === 'etudiant' ? await verifierPromo(inst.id, f, n) : null;
    const local: Ctx = { ...ctx, institutionId: inst.id, institution: inst.data()! };
    const direct = role === 'etudiant' && inst.get('inscriptionEtudiants') === 'directe';
    return transaction(async (tx) => {
      const ref = dans(inst.id, 'members').doc(ctx.uid);
      const m = (await tx.get(ref)).data();
      if (m?.statut === 'actif' && m.roles.includes(role)) return { institutionId: inst.id, statut: 'actif' };
      if (m?.statut === 'suspendu') throw refus('membre-suspendu', 'Votre accès à cet établissement est suspendu.', 'permission-denied');
      // Déjà membre avec un autre rôle : c'est à l'établissement de l'ajouter.
      if (m?.statut === 'actif') throw refus('deja-membre', 'Vous êtes déjà membre. Demandez ce rôle à votre administration.');
      const identite = await nomDe(ctx, tx);
      const promoId = role === 'etudiant' ? promoDe(f, n) : '';
      const base = {
        uid: ctx.uid, email: ctx.email, emailVerifie: ctx.emailVerifie, etablissement: inst.get('nom'), ...identite, roles: [role], statut: direct ? 'actif' : 'enAttente', droits: [], campus: [], classes: [],
        cibles: ciblesDe(promoId, []), promoId, filiere: f, niveau: n, groupe: '', campusId: offre?.campusId ?? '', matricule: '', createdAt: ts(ctx.maintenant),
      };
      if (direct) {
        const [e] = await inscrire(tx, local, [{ ...identite, email: ctx.email.toLowerCase(), matricule: '', filiere: f, niveau: n, groupe: '', campusId: offre?.campusId ?? '', uid: ctx.uid }]);
        base.matricule = e.matricule;
      }
      tx.set(ref, indexer('members', base));
      return { institutionId: inst.id, statut: base.statut };
    });
  },
};

const changerStatut: Action = {
  acces: { etablissement: ['membres.valider', 'membres.gerer'] },
  async faire(ctx, d) {
    const uid = id(d, 'uid'), vers = choix(d, 'statut', ['actif', 'suspendu', 'refuse'] as const);
    if (uid === ctx.uid) throw refus('soi-meme', 'Vous ne pouvez pas modifier votre propre accès.');
    await transaction(async (tx) => {
      const ref = dans(ctx.institutionId, 'members').doc(uid);
      const m = (await tx.get(ref)).data();
      if (!m) throw refus('introuvable', 'Membre introuvable.', 'not-found');
      if ((m.roles as string[]).some((r) => PRIVILEGIES.includes(r))) exiger(ctx, 'membres.gerer');
      verifierCampus(ctx, m.campusId);
      const maj: DocumentData = { statut: vers };
      if (vers === 'actif' && m.roles.includes('etudiant') && !m.matricule) {
        const [e] = await inscrire(tx, ctx, [{ prenom: m.prenom, nom: m.nom, email: m.email.toLowerCase(), matricule: '', filiere: m.filiere, niveau: m.niveau, groupe: '', campusId: m.campusId ?? '', uid }]);
        maj.matricule = e.matricule;
        maj.recherche = indexer('members', { ...m, matricule: e.matricule }).recherche;
      }
      tx.update(ref, maj);
      journalLocal(tx, ctx, `membre.${vers}`, uid, { avant: m.statut, roles: m.roles });
    });
  },
};

const changerRoles: Action = {
  acces: { etablissement: 'membres.gerer' }, recente: true,
  async faire(ctx, d) {
    const uid = id(d, 'uid'), roles = lireRoles(d);
    // Se retirer soi-même la direction laisserait l'espace sans responsable.
    if (uid === ctx.uid) throw refus('soi-meme', 'Vous ne pouvez pas modifier votre propre accès.');
    const du = date(d, 'accesDu', true), au = date(d, 'accesAu', true);
    await transaction(async (tx) => {
      const ref = dans(ctx.institutionId, 'members').doc(uid);
      const m = (await tx.get(ref)).data();
      if (!m) throw refus('introuvable', 'Membre introuvable.', 'not-found');
      if (roles.includes('etudiant') !== m.roles.includes('etudiant')) throw refus('roles', 'Le rôle étudiant dépend de l\'inscription.', 'invalid-argument');
      const apres = { roles, droits: lireDroits(d), campus: textes(d, 'campus'), accesDu: du ? ts(du) : null, accesAu: au ? ts(au) : null };
      tx.update(ref, { ...apres, recherche: indexer('members', { ...m, roles }).recherche });
      journalLocal(tx, ctx, 'membre.roles', uid, { avant: m.roles, apres: roles, droits: apres.droits, campus: apres.campus });
    });
  },
};

// ── Abonnement, assistance, accès du support ─────────────────────────────────

/** Réservé aux responsables administratifs, même espace fermé. */
const abonnement: Action = {
  acces: { etablissement: 'abonnement.gerer' }, toujours: true,
  async faire(ctx) {
    const contrat = await pf('contrats').doc(ctx.institution.contratId).get();
    const [factures, paiements, effectifs, societe] = await Promise.all([
      pf('factures').where('contratId', '==', contrat.id).get(), pf('paiements').where('contratId', '==', contrat.id).get(),
      dans(ctx.institutionId, 'compteurs').doc('effectifs').get(), pf('parametres').doc('societe').get(),
    ]);
    const liste = (s: FirebaseFirestore.QuerySnapshot) => s.docs.map((x) => ({ id: x.id, ...(serialiser(x.data()) as object) }));
    return {
      contrat: { id: contrat.id, ...(serialiser(contrat.data() ?? {}) as object) }, factures: liste(factures), paiements: liste(paiements),
      etudiants: effectifs.get('etudiants') ?? 0, societe: serialiser(societe.data() ?? {}), etat: ctx.institution.etat, acces: ctx.institution.acces,
    };
  },
};

const ticketEcrire: Action = {
  acces: { etablissement: 'assistance.gerer' }, toujours: true,
  async faire(ctx, d) {
    const message = { texte: texte(d, 'texte', { max: 5000 }), uid: ctx.uid, equipe: false, le: ts(ctx.maintenant) };
    const lot = db.batch();
    let ref;
    if (d.ticketId) {
      ref = dans(ctx.institutionId, 'tickets').doc(id(d, 'ticketId'));
      if (!(await ref.get()).exists) throw interdit();
      lot.update(ref, { statut: 'ouvert', majLe: ts(ctx.maintenant) });
    } else {
      ref = dans(ctx.institutionId, 'tickets').doc();
      lot.create(ref, {
        institutionId: ctx.institutionId, etablissement: ctx.institution.nom, sujet: texte(d, 'sujet', { max: 150 }), statut: 'ouvert',
        priorite: choix(d, 'priorite', ['normale', 'haute'] as const, 'normale'), creeLe: ts(ctx.maintenant), majLe: ts(ctx.maintenant), par: ctx.email,
      });
    }
    lot.create(ref.collection('echanges').doc(), message);
    await lot.commit();
    return { ticketId: ref.id };
  },
};

const accesRepondre: Action = {
  acces: { etablissement: 'parametres.gerer' }, recente: true,
  async faire(ctx, d) {
    const accorde = booleen(d, 'accorde');
    await transaction(async (tx) => {
      const a = await tx.get(dans(ctx.institutionId, 'acces_support').doc(id(d, 'demandeId')));
      const s = a.get('statut');
      if (!(s === 'demande' || (s === 'accorde' && !accorde))) throw refus('acces-clos', 'Cette demande a déjà été traitée.');
      tx.update(a.ref, {
        statut: accorde ? 'accorde' : s === 'accorde' ? 'retire' : 'refuse', reponduLe: ts(ctx.maintenant), reponduPar: ctx.uid,
        expireLe: accorde ? ts(plusJours(ctx.maintenant, a.get('heures') / 24)) : null,
      });
      journalLocal(tx, ctx, accorde ? 'support.accord' : 'support.refus', a.id, { motif: a.get('motif'), heures: a.get('heures') });
      journaliser(tx, ctx, accorde ? 'acces.accord' : 'acces.refus', a.id, {}, ctx.institutionId);
    });
  },
};

/** Fichier complet d'une collection, pour les archives de l'établissement. */
const exporter: Action = {
  acces: { etablissement: 'export.lire' }, lecture: true,
  async faire(ctx, d) {
    const collection = choix(d, 'collection', ['inscriptions', 'notes', 'absences', 'resultats', 'matieres', 'classes'] as const);
    if (ctx.membre.campus?.length && collection !== 'inscriptions') throw refus('campus', 'Cet export couvre tous les campus.', 'permission-denied');
    let q: FirebaseFirestore.Query = dans(ctx.institutionId, collection).orderBy('__name__').limit(1000);
    if (d.apres) q = q.startAfter(id(d, 'apres'));
    const s = await q.get();
    const lignes = s.docs.filter((x) => !ctx.membre.campus?.length || ctx.membre.campus.includes(x.get('campusId')));
    if (!d.apres) await journalLocal(null, ctx, 'export', collection);
    return { lignes: lignes.map((x) => ({ id: x.id, ...(serialiser(x.data()) as object), recherche: undefined })), suite: s.size === 1000 ? s.docs[999].id : null };
  },
};

/** Une personne quitte d'elle-même un établissement. Ses données y restent. */
const quitter: Action = {
  acces: 'connecte',
  async faire(ctx, d) {
    const ref = dans(id(d, 'institutionId'), 'members').doc(ctx.uid);
    await transaction(async (tx) => {
      const m = (await tx.get(ref)).data();
      if (!membreActif(m, ctx.maintenant)) throw interdit();
      if (m.roles.includes('administrateur')) throw refus('responsable', 'Un responsable doit d\'abord transmettre son rôle.');
      tx.update(ref, { statut: 'parti' });
    });
  },
};

export const actions: Record<string, Action> = {
  'public.etablissement': parCode, 'public.invitation': infoInvitation,
  'adhesion.accepter': accepter, 'adhesion.demander': demanderAdhesion, 'adhesion.quitter': quitter,
  'parametres.enregistrer': parametres, 'parametres.frais': activerFrais, 'structure.enregistrer': structure, 'filiere.enregistrer': filiere,
  'membre.inviter': inviterMembre, 'membre.statut': changerStatut, 'membre.roles': changerRoles,
  'abonnement.consulter': abonnement, 'ticket.ecrire': ticketEcrire, 'support.repondre': accesRepondre, 'export.lire': exporter,
};
