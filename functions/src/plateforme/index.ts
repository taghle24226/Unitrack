import { DocumentData, DocumentSnapshot, FieldValue } from 'firebase-admin/firestore';
import { mensualise, solde } from '../facturation/argent';
import { accesPour, inviter } from '../etablissement/activation';
import { echeances } from '../facturation';
import {
  Action, Ctx, EMULATEUR, PermissionPlateforme, auth, booleen, choix, dans, db, email, entier, etab, id, journaliser,
  pf, plusJours, refus, texte, textes, transaction, ts, versDate,
} from '../noyau';

const PERMISSIONS: PermissionPlateforme[] = ['proprietaire', 'etablissements', 'offres', 'facturation', 'assistance', 'audit'];

// ── Établissements ───────────────────────────────────────────────────────────

const lireEtab = async (d: Record<string, unknown>) => {
  const e = await etab(id(d, 'institutionId')).get();
  if (!e.exists) throw refus('introuvable', 'Établissement introuvable.', 'not-found');
  return e;
};

/** Suspendre, réactiver ou archiver ne supprime jamais rien. */
const changerEtat: Action = {
  acces: { plateforme: 'etablissements' }, recente: true,
  async faire(ctx, d) {
    const vers = choix(d, 'etat', ['actif', 'suspendu', 'archive'] as const);
    const motif = texte(d, 'motif', { max: 500 });
    const e = await lireEtab(d);
    return transaction(async (tx) => {
      const inst = await tx.get(e.ref);
      const contrat = await tx.get(pf('contrats').doc(inst.get('contratId')));
      if (inst.get('etat') === vers) throw refus('etat', 'L\'établissement est déjà dans cet état.');
      const acces = accesPour(vers, contrat.get('statut') ?? 'expire');
      tx.update(inst.ref, { etat: vers, acces, etatMotif: motif, etatDepuis: ts(ctx.maintenant) });
      journaliser(tx, ctx, `etablissement.${vers}`, inst.id, { motif, avant: inst.get('etat') }, inst.id);
      return { acces };
    });
  },
};

const modifierFiche: Action = {
  acces: { plateforme: 'etablissements' },
  async faire(ctx, d) {
    const e = await lireEtab(d);
    const maj = {
      nom: texte(d, 'nom', { max: 150 }), sigle: texte(d, 'sigle', { max: 20, facultatif: true }), pays: texte(d, 'pays', { max: 60 }),
      ville: texte(d, 'ville', { max: 80, facultatif: true }), responsable: { nom: texte(d, 'contact', { max: 100 }), email: email(d) },
    };
    const lot = db.batch();
    lot.update(e.ref, maj);
    journaliser(lot, ctx, 'etablissement.fiche', e.id, { avant: { nom: e.get('nom'), responsable: e.get('responsable') ?? null } }, e.id);
    await lot.commit();
  },
};

const renvoyerInvitation: Action = {
  acces: { plateforme: 'etablissements' }, recente: true,
  async faire(ctx, d) {
    const e = await lireEtab(d);
    const enCours = await pf('invitations').where('institutionId', '==', e.id).where('statut', '==', 'enAttente').get();
    await transaction(async (tx) => {
      // L'ancien lien ne marche plus dès qu'un nouveau est envoyé.
      for (const i of enCours.docs) if (i.get('roles')?.includes('administrateur')) tx.update(i.ref, { statut: 'revoquee' });
      inviter(tx, ctx, e.id, e.get('nom'), { email: email(d), roles: ['administrateur'], nom: texte(d, 'contact', { max: 100 }), prenom: '' });
      journaliser(tx, ctx, 'invitation.responsable', e.id, {}, e.id);
    });
  },
};

/** Compteurs d'usage, sans lire le contenu pédagogique. */
const consommation: Action = {
  acces: { plateforme: 'etablissements' },
  async faire(ctx, d) {
    const e = await lireEtab(d);
    const n = async (c: string) => (await dans(e.id, c).count().get()).data().count;
    const [effectifs, membres, campus, classes] = await Promise.all([
      dans(e.id, 'compteurs').doc('effectifs').get(), n('members'),
      dans(e.id, 'structures').where('type', '==', 'campus').count().get(), n('classes'),
    ]);
    return { etudiants: effectifs.get('etudiants') ?? 0, membres, campus: campus.data().count, classes, quotas: e.get('quotas') };
  },
};

// ── Indicateurs ──────────────────────────────────────────────────────────────

/**
 * Chaque chiffre est renvoyé avec sa définition et la liste des pièces qui le
 * composent. Les montants sont groupés par devise et jamais additionnés entre
 * eux. L'identifiant d'une pièce est celui de la page à ouvrir : la facture ou
 * l'établissement. Un essai ou une facture non réglée n'est pas un encaissement.
 */
const indicateurs: Action = {
  acces: { plateforme: 'facturation' },
  async faire(ctx, d) {
    const jours = entier(d, 'jours', 1, 3660, 30);
    const debut = plusJours(ctx.maintenant, -jours), avant = plusJours(debut, -jours);
    const [etabs, contrats, factures, paiements, remboursements] = (await Promise.all([
      db.collection('institutions').get(), pf('contrats').get(), pf('factures').get(), pf('paiements').get(), pf('remboursements').get(),
    ])).map((s) => s.docs);
    const contratDe = new Map(contrats.map((c) => [c.id, c]));
    const nom = (e: DocumentSnapshot) => e.get('nom') as string;
    const statut = (e: DocumentSnapshot) => contratDe.get(e.get('contratId'))?.get('statut');
    const entre = (v: unknown, a: Date, b: Date) => { const t = versDate(v); return t !== null && t > a && t <= b; };
    const parDevise = (l: { devise: string; montant: number }[]) =>
      l.reduce<Record<string, number>>((m, x) => ({ ...m, [x.devise]: (m[x.devise] ?? 0) + x.montant }), {});
    const piece = (id: string, libelle: string, montant?: number, devise?: string, le?: unknown) =>
      ({ id, libelle, montant: montant ?? null, devise: devise ?? null, le: versDate(le)?.toISOString() ?? null });
    const actifs = etabs.filter((e) => e.get('etat') === 'actif' && ['actif', 'grace'].includes(statut(e)));
    const essais = etabs.filter((e) => e.get('etat') === 'actif' && statut(e) === 'essai');
    const echeance = contrats.filter((c) => ['essai', 'actif'].includes(c.get('statut'))
      && entre(c.get('fin'), ctx.maintenant, plusJours(ctx.maintenant, 30)));
    const dues = factures.filter((f) => ['emise', 'partielle'].includes(f.get('statut')) && solde(f.data() as never) > 0);
    const emises = factures.filter((f) => entre(f.get('emiseLe'), debut, ctx.maintenant));
    const recus = (a: Date, b: Date) => paiements.filter((p) => p.get('statut') === 'valide' && entre(p.get('valideLe'), a, b));
    const rendus = remboursements.filter((r) => entre(r.get('creeLe'), debut, ctx.maintenant));
    const somme = (l: DocumentData[], champ = 'montant') => parDevise(l.map((x) => ({ devise: x.get('devise'), montant: x.get(champ) })));
    // Revenu récurrent : contrats réglés et en cours, ramenés au mois.
    const recurrents = contrats.filter((c) => ['actif', 'grace'].includes(c.get('statut')) && c.get('montant') > 0);
    const pMontant = (p: DocumentSnapshot) => piece(p.get('factureId'), `${p.get('client')} · ${p.get('reference')}`, p.get('montant'), p.get('devise'), p.get('valideLe'));
    return {
      periodeJours: jours,
      nombres: {
        actifs: { valeur: actifs.length, liste: actifs.map((e) => piece(e.id, nom(e))) },
        essais: { valeur: essais.length, liste: essais.map((e) => piece(e.id, nom(e))) },
        echeances: { valeur: echeance.length, liste: echeance.map((c) => piece(c.get('institutionId'), c.get('client.etablissement'), undefined, undefined, c.get('fin'))) },
        impayees: { valeur: dues.length, liste: dues.map((f) => piece(f.id, `${f.get('numero')} · ${f.get('client.etablissement')}`, solde(f.data() as never), f.get('devise'), f.get('echeance'))) },
      },
      montants: {
        facture: { valeurs: somme(emises, 'total'), liste: emises.map((f) => piece(f.id, `${f.get('numero')} · ${f.get('client.etablissement')}`, f.get('total'), f.get('devise'), f.get('emiseLe'))) },
        encaisse: { valeurs: somme(recus(debut, ctx.maintenant)), avant: somme(recus(avant, debut)), liste: recus(debut, ctx.maintenant).map(pMontant) },
        rembourse: { valeurs: somme(rendus), liste: rendus.map((r) => piece(r.get('factureId'), r.get('factureNumero'), r.get('montant'), r.get('devise'), r.get('creeLe'))) },
        du: { valeurs: parDevise(dues.map((f) => ({ devise: f.get('devise'), montant: solde(f.data() as never) }))), liste: dues.map((f) => piece(f.id, `${f.get('numero')} · ${f.get('client.etablissement')}`, solde(f.data() as never), f.get('devise'), f.get('echeance'))) },
        recurrent: {
          valeurs: parDevise(recurrents.map((c) => ({ devise: c.get('devise'), montant: mensualise(c.get('montant'), c.get('dureeMois')) }))),
          liste: recurrents.map((c) => piece(c.get('institutionId'), c.get('client.etablissement'), mensualise(c.get('montant'), c.get('dureeMois')), c.get('devise'), c.get('fin'))),
        },
      },
    };
  },
};

// ── Assistance ───────────────────────────────────────────────────────────────

const ticketRepondre: Action = {
  acces: { plateforme: 'assistance' },
  async faire(ctx, d) {
    const e = await lireEtab(d);
    const t = dans(e.id, 'tickets').doc(id(d, 'ticketId'));
    const lot = db.batch();
    lot.create(t.collection('echanges').doc(), { texte: texte(d, 'texte', { max: 5000 }), uid: ctx.uid, equipe: true, le: ts(ctx.maintenant) });
    lot.update(t, { statut: choix(d, 'statut', ['ouvert', 'enCours', 'resolu'] as const, 'enCours'), majLe: ts(ctx.maintenant) });
    journaliser(lot, ctx, 'ticket.reponse', t.id, {}, e.id);
    await lot.commit();
  },
};

const annoncePublier: Action = {
  acces: { plateforme: 'assistance' },
  async faire(ctx, d) {
    const cibles = textes(d, 'institutions', 500);
    const ref = pf('annonces').doc();
    const connus = (await db.collection('institutions').where('etat', '==', 'actif').select().get()).docs.map((x) => x.id);
    const vers = cibles.length ? connus.filter((x) => cibles.includes(x)) : connus;
    const lot = db.batch();
    const annonce = {
      titre: texte(d, 'titre', { max: 150 }), texte: texte(d, 'texte', { max: 3000 }), niveau: choix(d, 'niveau', ['info', 'maintenance', 'incident'] as const, 'info'),
      publieeLe: ts(ctx.maintenant), jusquau: ts(plusJours(ctx.maintenant, entier(d, 'jours', 1, 90, 7))),
    };
    lot.create(ref, { ...annonce, institutions: vers });
    // Une copie par établissement : chacun ne lit que son propre espace.
    for (const i of vers) lot.create(dans(i, 'annonces_plateforme').doc(ref.id), annonce);
    journaliser(lot, ctx, 'annonce.publication', ref.id, { destinataires: vers.length });
    await lot.commit();
    return { annonceId: ref.id };
  },
};

/** L'établissement décide : sans son accord, rien n'est consultable. */
const accesDemander: Action = {
  acces: { plateforme: 'assistance' }, recente: true,
  async faire(ctx, d) {
    const e = await lireEtab(d);
    const ref = dans(e.id, 'acces_support').doc();
    const lot = db.batch();
    lot.create(ref, {
      motif: texte(d, 'motif', { max: 1000 }), heures: entier(d, 'heures', 1, 72, 4), statut: 'demande', uid: ctx.uid, email: ctx.email,
      demandeLe: ts(ctx.maintenant), expireLe: null,
    });
    journaliser(lot, ctx, 'acces.demande', ref.id, { motif: d.motif }, e.id);
    await lot.commit();
    return { demandeId: ref.id };
  },
};

/**
 * Diagnostic technique pendant un accès accordé : volumes et réglages. Les
 * notes, messages et pièces d'étudiants n'y figurent jamais.
 */
const accesDiagnostic: Action = {
  acces: { plateforme: 'assistance' }, recente: true,
  async faire(ctx, d) {
    const e = await lireEtab(d);
    const a = await dans(e.id, 'acces_support').doc(id(d, 'demandeId')).get();
    if (a.get('uid') !== ctx.uid || a.get('statut') !== 'accorde' || versDate(a.get('expireLe'))! <= ctx.maintenant) {
      throw refus('acces-support', 'Aucun accès en cours pour cet établissement.', 'permission-denied');
    }
    const collections = ['members', 'filieres', 'matieres', 'classes', 'cours', 'devoirs', 'rendus', 'edt', 'inscriptions'];
    const volumes = Object.fromEntries(await Promise.all(collections.map(async (c) =>
      [c, (await dans(e.id, c).count().get()).data().count])));
    const lot = db.batch();
    lot.update(a.ref, { consultations: FieldValue.increment(1), derniereLe: ts(ctx.maintenant) });
    journaliser(lot, ctx, 'acces.consultation', a.id, { volumes: true }, e.id);
    await lot.commit();
    return { volumes, calendrier: e.get('calendrier'), modules: e.get('modules'), acces: e.get('acces') };
  },
};

// ── Équipe, société, échéances ───────────────────────────────────────────────

const equipeEnregistrer: Action = {
  acces: { plateforme: 'proprietaire' }, recente: true,
  async faire(ctx, d) {
    const perms = textes(d, 'permissions').filter((p) => PERMISSIONS.includes(p as never) && p !== 'proprietaire');
    const compte = await auth.getUserByEmail(email(d)).catch(() => null);
    if (!compte) throw refus('compte', 'Cette personne doit d\'abord créer son compte UniTrack.', 'not-found');
    const ref = pf('equipe').doc(compte.uid);
    await transaction(async (tx) => {
      const m = await tx.get(ref);
      if ((m.get('permissions') ?? []).includes('proprietaire')) throw refus('proprietaire', 'Le propriétaire ne se modifie pas ici.');
      tx.set(ref, { email: compte.email, nom: texte(d, 'nom', { max: 100 }), permissions: perms, actif: booleen(d, 'actif', true), majLe: ts(ctx.maintenant) });
      journaliser(tx, ctx, 'equipe.droits', compte.uid, { avant: m.get('permissions') ?? [], apres: perms, actif: d.actif ?? true });
    });
  },
};

const societeEnregistrer: Action = {
  acces: { plateforme: 'proprietaire' }, recente: true,
  async faire(ctx, d) {
    const champs = ['nom', 'adresse', 'pays', 'email', 'telephone', 'identifiant', 'banque', 'compte', 'mentions'] as const;
    const s = Object.fromEntries(champs.map((c) => [c, texte(d, c, { max: 500, facultatif: c !== 'nom' })]));
    const lot = db.batch();
    lot.set(pf('parametres').doc('societe'), s);
    journaliser(lot, ctx, 'societe.identite', 'societe');
    await lot.commit();
  },
};

/** Aucun service d'envoi n'est branché : l'équipe transmet le message, puis le note. */
const courrielTransmis: Action = {
  acces: { plateforme: 'etablissements' },
  async faire(ctx, d) {
    const c = await pf('courriels').doc(id(d, 'courrielId')).get();
    if (!c.exists) throw refus('introuvable', 'Message introuvable.', 'not-found');
    const lot = db.batch();
    lot.update(c.ref, { statut: 'transmis', transmisLe: ts(ctx.maintenant), transmisPar: ctx.uid });
    journaliser(lot, ctx, 'courriel.transmis', c.id, { sujet: c.get('sujet') }, c.get('institutionId') ?? '');
    await lot.commit();
  },
};

const lancerEcheances: Action = { acces: { plateforme: 'facturation' }, faire: (ctx) => echeances(ctx) };

/** Horloge contrôlée des démonstrations. N'existe pas hors des émulateurs. */
const horloge: Action = {
  acces: { plateforme: 'proprietaire' },
  async faire(_, d) {
    if (!EMULATEUR) throw refus('demo', 'Réservé aux émulateurs.', 'permission-denied');
    await pf('demo').doc('horloge').set({ decalageJours: entier(d, 'jours', 0, 3650) });
  },
};

const lireCode: Action = {
  acces: { plateforme: 'etablissements' },
  async faire(_ctx: Ctx, d) {
    const e = await lireEtab(d);
    return { code: e.get('code') };
  },
};

export const actions: Record<string, Action> = {
  'plateforme.indicateurs': indicateurs,
  'plateforme.etat': changerEtat,
  'plateforme.fiche': modifierFiche,
  'plateforme.invitation': renvoyerInvitation,
  'plateforme.consommation': consommation,
  'plateforme.code': lireCode,
  'plateforme.ticket': ticketRepondre,
  'plateforme.annonce': annoncePublier,
  'plateforme.acces.demander': accesDemander,
  'plateforme.acces.diagnostic': accesDiagnostic,
  'plateforme.equipe': equipeEnregistrer,
  'plateforme.societe': societeEnregistrer,
  'plateforme.courriel': courrielTransmis,
  'plateforme.echeances': lancerEcheances,
  'plateforme.horloge': horloge,
};
