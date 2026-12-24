import { randomInt } from 'node:crypto';
import { DocumentData, DocumentSnapshot, FieldValue, Timestamp, Transaction } from 'firebase-admin/firestore';
import { Ligne, deviseConnue, montantValide, prixTranche, solde, statutFacture, totalLignes, Tarif } from './argent';
import { accesPour, activerContrat, creerEtablissement } from './activation';
import {
  Action, Ctx, Donnees, EMULATEUR, booleen, choix, courriel, date, db, email, empreinte, entier, etab, id, jeton,
  journaliser, limiter, objets, pf, plusJours, refus, reserver, texte, textes, ts, versDate,
} from './noyau';
import { deposerJustificatif } from './fichiers';

const compteurs = () => pf('compteurs');
const annee = (ctx: Ctx) => ctx.maintenant.getUTCFullYear();

// ── Offres ───────────────────────────────────────────────────────────────────

export const MODULES = ['finances', 'rapports', 'automatisations', 'multicampus', 'assistance'] as const;

/**
 * Effet d'un retard de paiement, écrit au contrat. « continuite » : l'accès
 * reste complet, les responsables sont prévenus et le propriétaire décide.
 * « lectureSeule » : consultation et export seulement après la grâce.
 */
const RETARDS = ['continuite', 'lectureSeule'] as const;
/** Un établissement public peut démarrer sur bon de commande, payé après. */
const DEMARRAGES = ['paiement', 'bonCommande'] as const;

function lireTarif(d: Donnees): Tarif {
  const devise = texte(d, 'devise', { max: 3 });
  if (!deviseConnue(devise)) throw refus('devise', 'Devise non prise en charge.', 'invalid-argument');
  const tranches = objets(d, 'tranches', 20).map((t) => ({
    jusqua: t.jusqua === null || t.jusqua === undefined ? null : entier(t, 'jusqua', 1, 1_000_000),
    prix: t.prix === null || t.prix === undefined ? null : montant(t, 'prix'),
  }));
  if (!tranches.length || tranches.filter((t) => t.jusqua === null).length > 1) {
    throw refus('tranches', 'Indiquez au moins une tranche, et une seule sans limite.', 'invalid-argument');
  }
  const options: Record<string, number> = {};
  for (const [m, v] of Object.entries((d.optionsModules ?? {}) as Donnees)) {
    if (!MODULES.includes(m as never) || !montantValide(v)) throw refus('invalide', 'Option invalide.', 'invalid-argument');
    options[m] = v;
  }
  return { devise, dureeMois: entier(d, 'dureeMois', 1, 60, 12), tranches, optionsModules: options };
}

function montant(d: Donnees, champ: string, min = 0): number {
  const v = d[champ];
  if (!montantValide(v) || v < min) throw refus('montant', 'Montant invalide : un entier en plus petite unité est attendu.', 'invalid-argument');
  return v;
}

/** Une version publiée ne change plus : une modification en crée une nouvelle. */
const offreEnregistrer: Action = {
  acces: { plateforme: 'offres' }, recente: true,
  async faire(ctx, d) {
    const ref = pf('offres').doc(id(d, 'offreId'));
    const tarif = lireTarif(d);
    const modules = textes(d, 'modules').filter((m) => MODULES.includes(m as never));
    const quotas = { campus: entier(d, 'campusMax', 1, 1000, 1), stockageMo: entier(d, 'stockageMo', 100, 10_000_000, 5000) };
    return db.runTransaction(async (tx) => {
      const actuelle = await tx.get(ref);
      const version = ((actuelle.get('version') as number | undefined) ?? 0) + 1;
      const contenu = {
        nom: texte(d, 'nom', { max: 60 }), description: texte(d, 'description', { max: 500, facultatif: true }), modules, quotas, tarif,
        essaiJours: entier(d, 'essaiJours', 0, 180, 0), graceJours: entier(d, 'graceJours', 0, 180, 15),
        renouvellementAuto: booleen(d, 'renouvellementAuto'), retard: choix(d, 'retard', RETARDS, 'continuite'), version,
      };
      tx.set(ref, { ...contenu, publiee: booleen(d, 'publiee', true), ordre: entier(d, 'ordre', 0, 100, 0), modifieeLe: ts(ctx.maintenant) });
      tx.create(ref.collection('versions').doc(String(version)), { ...contenu, creeLe: ts(ctx.maintenant), creePar: ctx.uid });
      journaliser(tx, ctx, 'offre.version', ref.id, { version });
      return { version };
    });
  },
};

const offreRetirer: Action = {
  acces: { plateforme: 'offres' },
  async faire(ctx, d) {
    const ref = pf('offres').doc(id(d, 'offreId'));
    await ref.update({ publiee: booleen(d, 'publiee') });
    await journaliser(null, ctx, 'offre.visibilite', ref.id, { publiee: d.publiee });
  },
};

/**
 * Présentation des offres, sans aucun prix : un étudiant ou un enseignant peut
 * ouvrir cette page. Le tarif n'est donné que dans le devis de l'établissement.
 */
export const offresPubliques: Action = {
  acces: 'public',
  async faire() {
    const s = await pf('offres').where('publiee', '==', true).get();
    return {
      offres: s.docs.map((o) => o.data()).map((o, i) => ({
        id: s.docs[i].id, nom: o.nom, description: o.description, modules: o.modules, campus: o.quotas.campus,
        essai: o.essaiJours > 0, ordre: o.ordre,
      })).sort((a, b) => a.ordre - b.ordre),
      demonstration: EMULATEUR,
    };
  },
};

// ── Demande d'une université ─────────────────────────────────────────────────

const demander: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const adresse = email(d);
    await limiter(`demande:${adresse}`, 5, 24 * 60, ctx.maintenant);
    await limiter(`demande-origine:${ctx.origine}`, 30, 60, ctx.maintenant);
    const offreId = id(d, 'offreId');
    if (!(await pf('offres').doc(offreId).get()).get('publiee')) throw refus('offre', 'Cette offre n\'est plus proposée.');
    const ref = pf('demandes').doc();
    const secret = String(randomInt(100000, 1000000));
    const suivi = jeton();
    const lot = db.batch();
    lot.create(ref, {
      type: choix(d, 'type', ['devis', 'demonstration', 'essai'] as const, 'devis'), offreId, statut: 'aConfirmer',
      client: {
        etablissement: texte(d, 'etablissement', { max: 150 }), sigle: texte(d, 'sigle', { max: 20, facultatif: true }),
        contact: texte(d, 'contact', { max: 100 }), email: adresse, telephone: texte(d, 'telephone', { max: 30, facultatif: true }),
        pays: texte(d, 'pays', { max: 60 }), ville: texte(d, 'ville', { max: 80, facultatif: true }),
        langue: choix(d, 'langue', ['fr', 'ar', 'en'] as const, 'fr'),
        fuseau: fuseau(d), statutJuridique: choix(d, 'statutJuridique', ['public', 'prive'] as const, 'public'),
      },
      etudiants: entier(d, 'etudiants', 1, 1_000_000), campus: entier(d, 'campus', 1, 1000, 1),
      message: texte(d, 'message', { max: 2000, facultatif: true }), demonstration: EMULATEUR,
      creeLe: ts(ctx.maintenant),
    });
    // Secrets à part : l'équipe lit la demande, jamais le code du contact.
    lot.create(ref.collection('prive').doc('acces'), { code: empreinte(ref.id + secret), essais: 0, suivi: empreinte(suivi) });
    courriel(lot, ctx, { a: adresse, sujet: 'Confirmez votre demande UniTrack', corps: `Votre code de confirmation : ${secret}. Ce lien personnel ouvre le suivi de votre dossier.`, code: secret,
      lien: `/offres/suivi?dossier=${ref.id}&cle=${suivi}` });
    await lot.commit();
    return { demandeId: ref.id, suivi };
  },
};

export function fuseau(d: Donnees, champ = 'fuseau'): string {
  const f = texte(d, champ, { max: 60, facultatif: true }) || 'Africa/Nouakchott';
  try {
    new Intl.DateTimeFormat('fr', { timeZone: f });
    return f;
  } catch {
    throw refus('fuseau', 'Fuseau horaire inconnu.', 'invalid-argument');
  }
}

const confirmerContact: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const ref = pf('demandes').doc(id(d, 'demandeId'));
    const saisi = empreinte(ref.id + texte(d, 'code', { max: 10 }));
    const ok = await db.runTransaction(async (tx) => {
      const [dem, acces] = await tx.getAll(ref, ref.collection('prive').doc('acces'));
      if (!acces.exists) throw refus('introuvable', 'Demande introuvable.', 'not-found');
      if (dem.get('statut') !== 'aConfirmer') return true;
      if (acces.get('essais') >= 5) throw refus('trop-essais', 'Trop de tentatives. Refaites une demande.', 'resource-exhausted');
      if (acces.get('code') !== saisi) {
        tx.update(acces.ref, { essais: FieldValue.increment(1) });
        return false;
      }
      tx.update(ref, { statut: 'confirmee', confirmeeLe: ts(ctx.maintenant) });
      return true;
    });
    // Hors transaction : un refus à l'intérieur annulerait le décompte.
    if (!ok) throw refus('code', 'Code incorrect.');
  },
};

/** Le lien de suivi donne accès à ce seul dossier commercial. */
async function dossierSuivi(d: Donnees) {
  const ref = pf('demandes').doc(id(d, 'demandeId'));
  const [dem, acces] = await db.getAll(ref, ref.collection('prive').doc('acces'));
  if (!acces.exists || acces.get('suivi') !== empreinte(texte(d, 'suivi'))) {
    throw refus('introuvable', 'Demande introuvable.', 'not-found');
  }
  return dem;
}

/** Dates en texte ISO : le client n'a pas à connaître le format Firestore. */
export function serialiser(v: unknown): unknown {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (Array.isArray(v)) return v.map(serialiser);
  if (v && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, serialiser(x)]));
  return v;
}
const vue = (s: FirebaseFirestore.QuerySnapshot) => s.docs.map((x) => ({ id: x.id, ...(serialiser(x.data()) as object) }));

const suivre: Action = {
  acces: 'public',
  async faire(_, d) {
    const dem = await dossierSuivi(d);
    const [devis, contrats, factures, paiements, societe] = await Promise.all([
      pf('devis').where('demandeId', '==', dem.id).get(), pf('contrats').where('demandeId', '==', dem.id).get(), pf('factures').where('demandeId', '==', dem.id).get(),
      pf('paiements').where('demandeId', '==', dem.id).get(), pf('parametres').doc('societe').get(),
    ]);
    return {
      demande: { id: dem.id, ...(serialiser(dem.data()) as object) },
      devis: vue(devis).filter((x) => (x as DocumentData).statut !== 'brouillon'),
      contrats: contrats.docs.map((c) => ({
        id: c.id, statut: c.get('statut'), demarrage: c.get('demarrage') ?? '', ouvert: !!c.get('institutionId'),
        fin: serialiser(c.get('fin') ?? null), bonCommande: serialiser(c.get('bonCommande') ?? null),
      })),
      factures: vue(factures), paiements: vue(paiements), societe: serialiser(societe.data() ?? {}),
    };
  },
};

// ── Devis ────────────────────────────────────────────────────────────────────

function lignesDevis(d: Donnees, offre: DocumentData, etudiants: number, modules: string[]): Ligne[] {
  const libres = objets(d, 'lignes', 30).map((l) => {
    const quantite = entier(l, 'quantite', 1, 1_000_000, 1);
    const prixUnitaire = montant(l, 'prixUnitaire');
    return { libelle: texte(l, 'libelle'), quantite, prixUnitaire, montant: quantite * prixUnitaire };
  });
  const tarif = offre.tarif as Tarif;
  const prix = prixTranche(tarif, etudiants);
  if (prix === null && !libres.length) {
    throw refus('sur-devis', 'Cette tranche est sur devis : saisissez les lignes et leurs montants.');
  }
  const auto: Ligne[] = prix === null ? [] : [{
    libelle: `UniTrack ${offre.nom}, ${tarif.dureeMois} mois, jusqu'à ${etudiants} étudiants`, quantite: 1, prixUnitaire: prix, montant: prix,
  }, ...modules.filter((m) => !offre.modules.includes(m)).map((m) => {
    const p = tarif.optionsModules[m];
    if (p === undefined) throw refus('option', `Le module « ${m} » n'a pas de prix dans cette offre.`);
    return { libelle: `Option ${m}`, quantite: 1, prixUnitaire: p, montant: p };
  })];
  const lignes = [...auto, ...libres];
  if (!montantValide(totalLignes(lignes))) throw refus('montant', 'Montant trop élevé.', 'invalid-argument');
  return lignes;
}

/** Prix, quotas et modules sont calculés ici puis figés dans le devis. */
const devisCreer: Action = {
  acces: { plateforme: 'facturation' },
  async faire(ctx, d) {
    const dem = await pf('demandes').doc(id(d, 'demandeId')).get();
    if (!dem.exists) throw refus('introuvable', 'Demande introuvable.', 'not-found');
    if (dem.get('statut') === 'aConfirmer') throw refus('contact', 'Le contact n\'a pas confirmé son adresse.');
    const offre = (await pf('offres').doc(id(d, 'offreId')).get()).data();
    if (!offre) throw refus('offre', 'Offre introuvable.', 'not-found');
    const etudiants = entier(d, 'etudiants', 1, 1_000_000, dem.get('etudiants'));
    const modules = [...new Set([...offre.modules as string[], ...textes(d, 'modules').filter((m) => MODULES.includes(m as never))])];
    const lignes = lignesDevis(d, offre, etudiants, modules);
    const validite = entier(d, 'validiteJours', 1, 365, 30);
    return db.runTransaction(async (tx) => {
      const num = await reserver(tx, compteurs(), 'D', annee(ctx));
      const ref = pf('devis').doc();
      tx.create(ref, {
        numero: num.numeros[0], demandeId: dem.id, client: dem.get('client'), statut: 'envoye',
        offre: { id: d.offreId, nom: offre.nom, version: offre.version }, lignes, total: totalLignes(lignes), devise: offre.tarif.devise,
        dureeMois: offre.tarif.dureeMois, modules, graceJours: offre.graceJours, renouvellementAuto: offre.renouvellementAuto,
        retard: choix(d, 'retard', RETARDS, offre.retard ?? 'continuite'), demarrage: choix(d, 'demarrage', DEMARRAGES, 'paiement'),
        quotas: { ...offre.quotas, etudiants, campus: Math.max(offre.quotas.campus, dem.get('campus')) },
        depassementAutorise: booleen(d, 'depassementAutorise'), conditions: texte(d, 'conditions', { max: 5000, facultatif: true }),
        echeanceJours: entier(d, 'echeanceJours', 0, 365, 30),
        valableJusquau: ts(plusJours(ctx.maintenant, validite)), creeLe: ts(ctx.maintenant), demonstration: EMULATEUR,
      });
      num.valider();
      tx.update(dem.ref, { statut: 'devisEnvoye' });
      courriel(tx, ctx, { a: dem.get('client.email'), sujet: `Devis ${num.numeros[0]}`, corps: 'Votre devis est disponible dans votre espace de suivi.' });
      journaliser(tx, ctx, 'devis.envoi', ref.id, { numero: num.numeros[0], total: totalLignes(lignes) });
      return { devisId: ref.id, numero: num.numeros[0] };
    });
  },
};

const devisRepondre: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const dem = await dossierSuivi(d);
    const accepte = booleen(d, 'accepte');
    if (accepte && d.conditionsAcceptees !== true) throw refus('conditions', 'Les conditions doivent être acceptées.');
    const signataire = accepte ? texte(d, 'signataire', { max: 100 }) : '';
    return db.runTransaction(async (tx) => {
      const devis = await tx.get(pf('devis').doc(id(d, 'devisId')));
      const v = devis.data();
      if (!v || v.demandeId !== dem.id) throw refus('introuvable', 'Devis introuvable.', 'not-found');
      if (v.statut === 'accepte' && accepte) return { contratId: v.contratId, factureId: v.factureId };
      if (v.statut !== 'envoye') throw refus('devis-clos', 'Ce devis n\'attend plus de réponse.');
      if (versDate(v.valableJusquau)! < ctx.maintenant) throw refus('devis-expire', 'Ce devis a expiré. Demandez-en un nouveau.');
      if (!accepte) {
        tx.update(devis.ref, { statut: 'refuse', reponduLe: ts(ctx.maintenant) });
        return {};
      }
      const contrat = pf('contrats').doc();
      const facture = await emettre(tx, ctx, contrat.id, { ...v, demandeId: dem.id }, 'initiale');
      tx.create(contrat, {
        demandeId: dem.id, devisId: devis.id, institutionId: null, client: v.client, offre: v.offre, lignes: v.lignes,
        montant: v.total, devise: v.devise, dureeMois: v.dureeMois, modules: v.modules, quotas: v.quotas,
        depassementAutorise: v.depassementAutorise, graceJours: v.graceJours, renouvellementAuto: v.renouvellementAuto,
        retard: v.retard, demarrage: v.demarrage, bonCommande: null, factureInitiale: facture,
        echeanceJours: v.echeanceJours, conditions: v.conditions, statut: 'enAttente', debut: null, fin: null,
        facturesActivees: [], signataire, accepteLe: ts(ctx.maintenant), creeLe: ts(ctx.maintenant), demonstration: v.demonstration,
      });
      tx.update(devis.ref, { statut: 'accepte', reponduLe: ts(ctx.maintenant), signataire, contratId: contrat.id, factureId: facture });
      tx.update(dem.ref, { statut: 'acceptee' });
      return { contratId: contrat.id, factureId: facture };
    });
  },
};

// ── Bon de commande ──────────────────────────────────────────────────────────

/** Transmis par l'établissement : il ne vaut rien tant qu'il n'est pas vérifié. */
const bonTransmettre: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const dem = await dossierSuivi(d);
    await limiter(`bon:${dem.id}`, 10, 60, ctx.maintenant);
    const contrat = await pf('contrats').doc(id(d, 'contratId')).get();
    if (contrat.get('demandeId') !== dem.id) throw refus('introuvable', 'Contrat introuvable.', 'not-found');
    const numero = texte(d, 'numero', { max: 80 }), dateBon = date(d, 'date');
    const chemin = await deposerJustificatif(`plateforme/bons/${contrat.id}/${pf('contrats').doc().id}`, d.fichier);
    await db.runTransaction(async (tx) => {
      const c = await tx.get(contrat.ref);
      if (c.get('bonCommande.statut') === 'valide') throw refus('bon-clos', 'Le bon de commande est déjà validé.');
      tx.update(c.ref, { bonCommande: { numero, date: ts(dateBon), fichier: chemin, statut: 'transmis', transmisLe: ts(ctx.maintenant) } });
    });
  },
};

/** Après vérification humaine. N'enregistre aucun encaissement. */
const bonTraiter: Action = {
  acces: { plateforme: 'facturation' }, recente: true,
  async faire(ctx, d) {
    const accepte = booleen(d, 'accepte');
    const motif = accepte ? '' : texte(d, 'motif', { max: 500 });
    return db.runTransaction(async (tx) => {
      const c = await tx.get(pf('contrats').doc(id(d, 'contratId')));
      const bon = c.get('bonCommande');
      if (!bon) throw refus('introuvable', 'Aucun bon de commande transmis.', 'not-found');
      if (bon.statut === 'valide') return { dejaValide: true };
      if (bon.statut !== 'transmis') throw refus('bon-clos', 'Ce bon de commande a déjà été traité.');
      const facture = await tx.get(pf('factures').doc(c.get('factureInitiale')));
      const inst = c.get('institutionId') ? await tx.get(etab(c.get('institutionId'))) : null;
      const traite = { ...bon, statut: accepte ? 'valide' : 'rejete', motif, traiteLe: ts(ctx.maintenant), traitePar: ctx.uid };
      tx.update(c.ref, { bonCommande: traite });
      if (accepte) tx.update(facture.ref, { bonCommande: bon.numero });
      journaliser(tx, ctx, accepte ? 'bon.validation' : 'bon.rejet', c.id, { numero: bon.numero, motif });
      const active = accepte && c.get('demarrage') === 'bonCommande' && c.get('statut') === 'enAttente';
      if (active) activerContrat(tx, ctx, c, inst, { id: facture.id, objet: 'bonCommande' });
      return { active };
    });
  },
};

// ── Factures ─────────────────────────────────────────────────────────────────

/** Lit le compteur : à appeler avant toute écriture de la transaction. */
async function emettre(tx: Transaction, ctx: Ctx, contratId: string, c: DocumentData, objet: 'initiale' | 'renouvellement') {
  const societe = await tx.get(pf('parametres').doc('societe'));
  const num = await reserver(tx, compteurs(), 'F', annee(ctx));
  const ref = pf('factures').doc();
  const total = totalLignes(c.lignes as Ligne[]);
  tx.create(ref, {
    numero: num.numeros[0], contratId, demandeId: c.demandeId ?? '', institutionId: c.institutionId ?? '', client: c.client,
    // Copie de l'émetteur : la facture ne change pas si la société change.
    emetteur: societe.data() ?? {}, objet, lignes: c.lignes, devise: c.devise, dureeMois: c.dureeMois,
    total, credite: 0, paye: 0, rembourse: 0, solde: total, statut: 'emise',
    emiseLe: ts(ctx.maintenant), echeance: ts(plusJours(ctx.maintenant, c.echeanceJours ?? 30)), relances: 0,
    demonstration: EMULATEUR,
  });
  num.valider();
  courriel(tx, ctx, { a: c.client.email, sujet: `Facture ${num.numeros[0]}`, corps: 'Votre facture est disponible.', institutionId: c.institutionId ?? '' });
  journaliser(tx, ctx, 'facture.emission', ref.id, { numero: num.numeros[0], total, devise: c.devise, objet }, c.institutionId ?? '');
  return ref.id;
}

export async function renouvelerContrat(ctx: Ctx, contratId: string) {
  return db.runTransaction(async (tx) => {
    const c = await tx.get(pf('contrats').doc(contratId));
    if (!c.exists || !c.get('institutionId')) throw refus('introuvable', 'Contrat introuvable.', 'not-found');
    if (c.get('statut') === 'resilie') throw refus('resilie', 'Ce contrat est résilié.');
    // Une seule facture de renouvellement à la fois pour une même échéance.
    const cle = `${c.id}_${versDate(c.get('fin'))?.toISOString().slice(0, 10) ?? 'essai'}`;
    const verrou = await tx.get(pf('renouvellements').doc(cle));
    if (verrou.exists) {
      const f = await tx.get(pf('factures').doc(verrou.get('factureId')));
      if (f.get('statut') !== 'annulee') return { factureId: verrou.get('factureId') as string, dejaEmise: true };
    }
    const factureId = await emettre(tx, ctx, c.id, c.data()!, 'renouvellement');
    tx.set(verrou.ref, { factureId, creeLe: ts(ctx.maintenant) });
    return { factureId, dejaEmise: false };
  });
}

const renouveler: Action = {
  acces: { plateforme: 'facturation' },
  faire: (ctx, d) => renouvelerContrat(ctx, id(d, 'contratId')),
};

/** Fin anticipée : l'espace reste consultable et exportable, rien n'est effacé. */
const resilier: Action = {
  acces: { plateforme: 'facturation' }, recente: true,
  async faire(ctx, d) {
    const motif = texte(d, 'motif', { max: 500 });
    await db.runTransaction(async (tx) => {
      const c = await tx.get(pf('contrats').doc(id(d, 'contratId')));
      if (!c.exists || !c.get('institutionId')) throw refus('introuvable', 'Contrat introuvable.', 'not-found');
      if (c.get('statut') === 'resilie') throw refus('resilie', 'Ce contrat est résilié.');
      const inst = await tx.get(etab(c.get('institutionId')));
      tx.update(c.ref, { statut: 'resilie', resilieLe: ts(ctx.maintenant), motifFin: motif, finGrace: null });
      if (inst.get('contratId') === c.id) tx.update(inst.ref, { acces: accesPour(inst.get('etat'), 'resilie') });
      courriel(tx, ctx, {
        a: c.get('client.email'), institutionId: inst.id, sujet: 'Fin de votre contrat UniTrack',
        corps: 'Votre espace reste consultable et vos données exportables.',
      });
      journaliser(tx, ctx, 'contrat.resiliation', c.id, { motif }, inst.id);
    });
  },
};

/**
 * Montants d'une facture après une opération. Un trop-perçu est constaté, il
 * n'est jamais compté deux fois ni transformé en activation.
 */
const appliquer = (f: DocumentData, delta: Partial<Record<'paye' | 'credite' | 'rembourse', number>>) => {
  const n = {
    total: f.total as number, credite: f.credite + (delta.credite ?? 0),
    paye: f.paye + (delta.paye ?? 0), rembourse: f.rembourse + (delta.rembourse ?? 0),
  };
  return { ...n, solde: solde(n), statut: statutFacture(n) };
};

// ── Paiements ────────────────────────────────────────────────────────────────

/** Même référence bancaire = même virement. */
const cleReference = (moyen: string, reference: string) => empreinte(`${moyen}:${reference.toUpperCase().replace(/[\s-]/g, '')}`);

async function declarer(ctx: Ctx, d: Donnees, facture: DocumentSnapshot, par: string) {
  const f = facture.data()!;
  if (f.statut === 'annulee' || f.statut === 'payee') throw refus('facture-close', 'Cette facture n\'attend plus de paiement.');
  const m = montant(d, 'montant', 1);
  const devise = texte(d, 'devise', { max: 3 });
  if (devise !== f.devise) throw refus('devise', `Cette facture est en ${f.devise}.`);
  const reference = texte(d, 'reference', { max: 80 });
  const ref = pf('paiements').doc();
  const chemin = await deposerJustificatif(`plateforme/justificatifs/${facture.id}/${ref.id}`, d.justificatif);
  await db.runTransaction(async (tx) => {
    const cle = pf('references').doc(cleReference('virement', reference));
    if ((await tx.get(cle)).exists) throw refus('reference', 'Cette référence de virement a déjà été déclarée.', 'already-exists');
    tx.create(cle, { paiementId: ref.id });
    tx.create(ref, {
      factureId: facture.id, contratId: f.contratId, demandeId: f.demandeId, institutionId: f.institutionId, client: f.client.etablissement,
      montant: m, devise, moyen: 'virement', reference, justificatif: chemin, statut: 'declare', rembourse: 0,
      declareLe: ts(ctx.maintenant), declarePar: par, demonstration: EMULATEUR,
    });
  });
  return { paiementId: ref.id };
}

const paiementDeclarerPublic: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const dem = await dossierSuivi(d);
    await limiter(`paiement:${dem.id}`, 20, 60, ctx.maintenant);
    const f = await pf('factures').doc(id(d, 'factureId')).get();
    if (f.get('demandeId') !== dem.id) throw refus('introuvable', 'Facture introuvable.', 'not-found');
    return declarer(ctx, d, f, dem.get('client.email'));
  },
};

const paiementDeclarerEtablissement: Action = {
  acces: { etablissement: 'abonnement.gerer' }, toujours: true,
  async faire(ctx, d) {
    const f = await pf('factures').doc(id(d, 'factureId')).get();
    if (f.get('institutionId') !== ctx.institutionId) {
      // La facture initiale précède l'espace : elle se rattache par le contrat.
      const c = f.exists ? await pf('contrats').doc(f.get('contratId')).get() : null;
      if (c?.get('institutionId') !== ctx.institutionId) throw refus('introuvable', 'Facture introuvable.', 'not-found');
    }
    return declarer(ctx, d, f, ctx.email);
  },
};

/** Saisie directe d'un virement reçu, sans déclaration du client. */
const paiementSaisir: Action = {
  acces: { plateforme: 'facturation' },
  async faire(ctx, d) {
    const f = await pf('factures').doc(id(d, 'factureId')).get();
    if (!f.exists) throw refus('introuvable', 'Facture introuvable.', 'not-found');
    return declarer(ctx, d, f, ctx.email);
  },
};

interface Encaissement { paiement: DocumentSnapshot; facture: DocumentSnapshot; contrat: DocumentSnapshot; institution: DocumentSnapshot | null }

async function lireEncaissement(tx: Transaction, paiementId: string): Promise<Encaissement> {
  const paiement = await tx.get(pf('paiements').doc(paiementId));
  if (!paiement.exists) throw refus('introuvable', 'Paiement introuvable.', 'not-found');
  const facture = await tx.get(pf('factures').doc(paiement.get('factureId')));
  const contrat = await tx.get(pf('contrats').doc(facture.get('contratId')));
  const inst = contrat.get('institutionId') as string | null;
  return { paiement, facture, contrat, institution: inst ? await tx.get(etab(inst)) : null };
}

/** Constate un encaissement. Dernière lecture : le compteur de reçus. */
async function encaisser(tx: Transaction, ctx: Ctx, e: Encaissement, detail: DocumentData) {
  const f = e.facture.data()!, p = e.paiement.data()!;
  if (p.devise !== f.devise) throw refus('devise', `Cette facture est en ${f.devise}.`);
  if (f.statut === 'annulee') throw refus('facture-close', 'Cette facture est annulée.');
  const recu = await reserver(tx, compteurs(), 'R', annee(ctx));
  const apres = appliquer(f, { paye: p.montant });
  tx.update(e.paiement.ref, { statut: 'valide', recu: recu.numeros[0], valideLe: ts(ctx.maintenant), ...detail });
  recu.valider();
  tx.update(e.facture.ref, { ...apres, ...(apres.statut === 'payee' ? { payeeLe: ts(ctx.maintenant) } : {}) });
  journaliser(tx, ctx, 'paiement.validation', e.paiement.id,
    { factureId: e.facture.id, montant: p.montant, devise: p.devise, solde: apres.solde }, e.contrat.get('institutionId') ?? '');
  const active = apres.statut === 'payee' && f.statut !== 'payee';
  if (active) activerContrat(tx, ctx, e.contrat, e.institution, { id: e.facture.id, objet: f.objet });
  return { recu: recu.numeros[0], solde: apres.solde, statut: apres.statut, active };
}

const paiementValider: Action = {
  acces: { plateforme: 'facturation' }, recente: true,
  async faire(ctx, d) {
    const attendu = montant(d, 'montant', 1);
    return db.runTransaction(async (tx) => {
      const e = await lireEncaissement(tx, id(d, 'paiementId'));
      if (e.paiement.get('statut') === 'valide') return { dejaValide: true, recu: e.paiement.get('recu') };
      if (e.paiement.get('statut') !== 'declare') throw refus('paiement-clos', 'Ce paiement a déjà été traité.');
      // L'agent recopie le montant lu sur le relevé bancaire, pas sur la photo.
      if (attendu !== e.paiement.get('montant')) throw refus('rapprochement', 'Le montant du relevé ne correspond pas au montant déclaré.');
      return encaisser(tx, ctx, e, { validePar: ctx.uid });
    });
  },
};

const paiementRejeter: Action = {
  acces: { plateforme: 'facturation' },
  async faire(ctx, d) {
    const motif = texte(d, 'motif', { max: 500 });
    await db.runTransaction(async (tx) => {
      const p = await tx.get(pf('paiements').doc(id(d, 'paiementId')));
      if (p.get('statut') !== 'declare') throw refus('paiement-clos', 'Ce paiement a déjà été traité.');
      tx.update(p.ref, { statut: 'rejete', motifRejet: motif, rejeteLe: ts(ctx.maintenant), rejetePar: ctx.uid });
      // La référence est libérée : le client peut redéclarer avec la bonne pièce.
      tx.delete(pf('references').doc(cleReference(p.get('moyen'), p.get('reference'))));
      journaliser(tx, ctx, 'paiement.rejet', p.id, { motif }, p.get('institutionId'));
    });
  },
};

const avoirCreer: Action = {
  acces: { plateforme: 'facturation' }, recente: true,
  async faire(ctx, d) {
    const m = montant(d, 'montant', 1), motif = texte(d, 'motif', { max: 500 }), cle = id(d, 'cle');
    return db.runTransaction(async (tx) => {
      const f = await tx.get(pf('factures').doc(id(d, 'factureId')));
      if (!f.exists) throw refus('introuvable', 'Facture introuvable.', 'not-found');
      const ref = pf('avoirs').doc(cle);
      const deja = await tx.get(ref);
      if (deja.exists) return { numero: deja.get('numero') };
      if (m > f.get('total') - f.get('credite')) throw refus('montant', 'L\'avoir dépasse le montant de la facture.');
      const num = await reserver(tx, compteurs(), 'A', annee(ctx));
      const apres = appliquer(f.data()!, { credite: m });
      tx.create(ref, {
        numero: num.numeros[0], factureId: f.id, factureNumero: f.get('numero'), client: f.get('client'), montant: m, devise: f.get('devise'),
        motif, creeLe: ts(ctx.maintenant), creePar: ctx.uid, demonstration: EMULATEUR,
      });
      num.valider();
      // Un avoir ne vaut pas règlement : il n'active jamais de contrat.
      tx.update(f.ref, apres);
      journaliser(tx, ctx, 'avoir.emission', ref.id, { numero: num.numeros[0], montant: m, factureId: f.id }, f.get('institutionId'));
      return { numero: num.numeros[0], solde: apres.solde };
    });
  },
};

/** Ne rend que ce qui dépasse le dû : trop-perçu, ou somme couverte par un avoir. */
const rembourser: Action = {
  acces: { plateforme: 'facturation' }, recente: true,
  async faire(ctx, d) {
    const m = montant(d, 'montant', 1), motif = texte(d, 'motif', { max: 500 }), cle = id(d, 'cle');
    const reference = texte(d, 'reference', { max: 80 });
    return db.runTransaction(async (tx) => {
      const ref = pf('remboursements').doc(cle);
      const [p, deja] = await tx.getAll(pf('paiements').doc(id(d, 'paiementId')), ref);
      if (deja.exists) return { dejaFait: true };
      if (p.get('statut') !== 'valide') throw refus('paiement-clos', 'Seul un paiement validé peut être remboursé.');
      const f = await tx.get(pf('factures').doc(p.get('factureId')));
      if (m > p.get('montant') - p.get('rembourse')) throw refus('montant', 'Le remboursement dépasse le paiement.');
      if (m > -solde(f.data() as never)) {
        throw refus('remboursement', 'Émettez d\'abord un avoir : seul un trop-perçu peut être remboursé.');
      }
      const apres = appliquer(f.data()!, { rembourse: m });
      tx.create(ref, {
        paiementId: p.id, factureId: f.id, factureNumero: f.get('numero'), institutionId: f.get('institutionId'), montant: m,
        devise: f.get('devise'), motif, reference, creeLe: ts(ctx.maintenant), creePar: ctx.uid, demonstration: EMULATEUR,
      });
      tx.update(p.ref, { rembourse: FieldValue.increment(m) });
      tx.update(f.ref, apres);
      journaliser(tx, ctx, 'remboursement', ref.id, { montant: m, factureId: f.id }, f.get('institutionId'));
      return { solde: apres.solde };
    });
  },
};

const relancer: Action = {
  acces: { plateforme: 'facturation' },
  async faire(ctx, d) {
    const f = await pf('factures').doc(id(d, 'factureId')).get();
    if (!['emise', 'partielle'].includes(f.get('statut'))) throw refus('facture-close', 'Cette facture n\'attend plus de paiement.');
    const lot = db.batch();
    lot.update(f.ref, { relances: FieldValue.increment(1), relanceLe: ts(ctx.maintenant) });
    courriel(lot, ctx, { a: f.get('client.email'), sujet: `Rappel : facture ${f.get('numero')}`, corps: 'Cette facture reste à régler.', institutionId: f.get('institutionId') });
    journaliser(lot, ctx, 'facture.relance', f.id, {}, f.get('institutionId'));
    await lot.commit();
  },
};

// ── Essai ────────────────────────────────────────────────────────────────────

/** Autorisé au cas par cas par la plateforme. Gratuit : aucune facture. */
const essaiOuvrir: Action = {
  acces: { plateforme: 'facturation' }, recente: true,
  async faire(ctx, d) {
    return db.runTransaction(async (tx) => {
      const dem = await tx.get(pf('demandes').doc(id(d, 'demandeId')));
      if (!dem.exists) throw refus('introuvable', 'Demande introuvable.', 'not-found');
      if (dem.get('essaiContratId')) return { institutionId: dem.get('essaiContratId'), dejaOuvert: true };
      if (dem.get('statut') === 'aConfirmer') throw refus('contact', 'Le contact n\'a pas confirmé son adresse.');
      const offre = (await tx.get(pf('offres').doc(dem.get('offreId')))).data()!;
      const jours = entier(d, 'jours', 1, 180, offre.essaiJours || undefined);
      const prix = prixTranche(offre.tarif, dem.get('etudiants'));
      const ref = pf('contrats').doc();
      const c = {
        demandeId: dem.id, devisId: '', client: dem.get('client'), offre: { id: dem.get('offreId'), nom: offre.nom, version: offre.version },
        lignes: prix === null ? [] : [{ libelle: `UniTrack ${offre.nom}, ${offre.tarif.dureeMois} mois`, quantite: 1, prixUnitaire: prix, montant: prix }],
        montant: prix ?? 0, devise: offre.tarif.devise, dureeMois: offre.tarif.dureeMois, modules: offre.modules,
        quotas: { ...offre.quotas, etudiants: dem.get('etudiants') }, depassementAutorise: false, graceJours: offre.graceJours, retard: offre.retard ?? 'continuite',
        renouvellementAuto: false, echeanceJours: 30, conditions: '', statut: 'essai', debut: ts(ctx.maintenant),
        fin: ts(plusJours(ctx.maintenant, jours)), facturesActivees: [], creeLe: ts(ctx.maintenant), demonstration: EMULATEUR,
      };
      const institutionId = creerEtablissement(tx, ctx, ref.id, c);
      tx.create(ref, { ...c, institutionId });
      tx.update(dem.ref, { statut: 'essai', essaiContratId: ref.id });
      return { institutionId };
    });
  },
};

// ── Prestataire de paiement ──────────────────────────────────────────────────

export interface EvenementPaiement {
  id: string; type: 'reussi' | 'rembourse' | 'echoue'; transaction: string; factureId: string;
  institutionId: string; beneficiaire: string; montant: number; devise: string;
}

/** Un événement ne fait foi que signé, et concordant sur tous ses champs. */
export async function traiterEvenement(ctx: Ctx, fournisseur: string, beneficiaire: string, ev: EvenementPaiement) {
  return db.runTransaction(async (tx) => {
    const trace = pf('evenements').doc(`${fournisseur}_${empreinte(ev.id)}`);
    const pid = `${fournisseur}_${empreinte(ev.transaction)}`;
    const [deja, paiement, facture] = await tx.getAll(trace, pf('paiements').doc(pid), pf('factures').doc(ev.factureId || '_'));
    if (deja.exists) return { resultat: 'dejaTraite' };
    const noter = (resultat: string) => {
      tx.create(trace, { ...ev, fournisseur, resultat, recuLe: ts(ctx.maintenant) });
      return { resultat };
    };
    const f = facture.data();
    if (!f) return noter('commandeInconnue');
    // Avant tout le reste : l'espace a pu être créé entre deux envois du même règlement.
    if (ev.type === 'reussi' && paiement.exists) return noter(paiement.get('statut') === 'annule' ? 'dejaRembourse' : 'dejaEncaisse');
    const contrat = await tx.get(pf('contrats').doc(f.contratId));
    const inst = (contrat.get('institutionId') as string | null) ?? '';
    if (ev.beneficiaire !== beneficiaire) return noter('beneficiaireDifferent');
    if (ev.institutionId !== inst) return noter('etablissementDifferent');
    if (ev.devise !== f.devise) return noter('deviseDifferente');
    if (!montantValide(ev.montant) || ev.montant < 1) return noter('montantInvalide');
    if (ev.type === 'echoue') return noter('echec');
    if (ev.type === 'rembourse') {
      if (!paiement.exists) {
        // Arrivé avant l'événement de réussite : on s'en souvient.
        tx.create(paiement.ref, { factureId: facture.id, contratId: f.contratId, demandeId: f.demandeId, institutionId: inst, client: f.client.etablissement, montant: ev.montant, devise: ev.devise, moyen: fournisseur, reference: ev.transaction, statut: 'annule', rembourse: ev.montant, declareLe: ts(ctx.maintenant), demonstration: EMULATEUR });
        return noter('rembourseAvantReception');
      }
      if (paiement.get('statut') !== 'valide' || ev.montant > paiement.get('montant') - paiement.get('rembourse')) return noter('remboursementIncoherent');
      tx.update(paiement.ref, { rembourse: FieldValue.increment(ev.montant) });
      tx.update(facture.ref, appliquer(f, { rembourse: ev.montant }));
      return noter('rembourse');
    }
    if (f.statut === 'annulee') return noter('factureAnnulee');
    const institution = inst ? await tx.get(etab(inst)) : null;
    // Facture déjà soldée : l'argent reçu est un trop-perçu, sans activation.
    const recu = await reserver(tx, compteurs(), 'R', annee(ctx));
    const apres = appliquer(f, { paye: ev.montant });
    tx.create(paiement.ref, {
      factureId: facture.id, contratId: f.contratId, demandeId: f.demandeId, institutionId: inst, client: f.client.etablissement,
      montant: ev.montant, devise: ev.devise, moyen: fournisseur, reference: ev.transaction, statut: 'valide', rembourse: 0,
      recu: recu.numeros[0], declareLe: ts(ctx.maintenant), valideLe: ts(ctx.maintenant), demonstration: EMULATEUR,
    });
    recu.valider();
    tx.update(facture.ref, { ...apres, ...(apres.statut === 'payee' ? { payeeLe: ts(ctx.maintenant) } : {}) });
    if (apres.statut === 'payee' && f.statut !== 'payee') {
      activerContrat(tx, ctx, contrat, institution, { id: facture.id, objet: f.objet });
    }
    return noter('encaisse');
  });
}

// ── Échéances ────────────────────────────────────────────────────────────────

/** Une fois par jour. Rejouable : chaque transition vérifie l'état courant. */
export async function echeances(ctx: Ctx) {
  const suivi = { rappels: 0, graces: 0, expirations: 0, devis: 0 };
  const contrats = await pf('contrats').where('statut', 'in', ['essai', 'actif', 'grace']).get();
  for (const { ref } of contrats.docs) {
    let aRenouveler = false;
    await db.runTransaction(async (tx) => {
      const c = await tx.get(ref);
      const fin = versDate(c.get('fin'));
      if (!fin) return;
      const inst = await tx.get(etab(c.get('institutionId')));
      const statut = c.get('statut');
      const passer = (vers: 'grace' | 'expire', plus: DocumentData = {}) => {
        tx.update(ref, { statut: vers, ...plus });
        tx.update(inst.ref, { acces: accesPour(inst.get('etat'), vers) });
        courriel(tx, ctx, {
          a: c.get('client.email'), institutionId: inst.id,
          sujet: vers === 'grace' ? 'Votre abonnement est arrivé à échéance' : 'Votre espace est en lecture seule',
          corps: vers === 'grace' ? 'Votre accès reste complet, selon les conditions de votre contrat. Seuls les responsables reçoivent ce message.' : 'Vos données sont conservées. Consultation et export restent possibles.',
        });
        journaliser(tx, ctx, `contrat.${vers}`, ref.id, {}, inst.id);
      };
      if (statut !== 'grace' && fin <= ctx.maintenant) {
        const finGrace = plusJours(fin, statut === 'essai' ? 0 : c.get('graceJours') ?? 0);
        // Continuité prévue au contrat : l'accès n'est jamais réduit seul.
        const continu = statut !== 'essai' && c.get('retard') !== 'lectureSeule';
        if (continu || finGrace > ctx.maintenant) {
          passer('grace', { finGrace: ts(finGrace) });
          suivi.graces++;
        } else {
          passer('expire', { finGrace: null });
          suivi.expirations++;
        }
      } else if (statut === 'grace' && c.get('retard') === 'lectureSeule' && versDate(c.get('finGrace'))! <= ctx.maintenant) {
        passer('expire', { finGrace: null });
        suivi.expirations++;
      } else if (statut !== 'grace' && plusJours(fin, -30) <= ctx.maintenant && !c.get('rappelPour')?.isEqual?.(c.get('fin'))) {
        tx.update(ref, { rappelPour: c.get('fin') });
        courriel(tx, ctx, { a: c.get('client.email'), institutionId: inst.id, sujet: 'Votre abonnement arrive à échéance', corps: `Échéance le ${fin.toISOString().slice(0, 10)}.` });
        suivi.rappels++;
        aRenouveler = statut === 'actif' && c.get('renouvellementAuto') === true;
      }
    });
    if (aRenouveler) await renouvelerContrat(ctx, ref.id);
  }
  const devis = await pf('devis').where('statut', '==', 'envoye').get();
  for (const x of devis.docs) {
    if (versDate(x.get('valableJusquau'))! < ctx.maintenant) {
      await x.ref.update({ statut: 'expire' });
      suivi.devis++;
    }
  }
  return suivi;
}

export const actions: Record<string, Action> = {
  'public.offres': offresPubliques,
  'public.demande': demander,
  'public.confirmer': confirmerContact,
  'public.suivi': suivre,
  'public.devis': devisRepondre,
  'public.paiement': paiementDeclarerPublic,
  'offre.enregistrer': offreEnregistrer,
  'offre.visibilite': offreRetirer,
  'devis.creer': devisCreer,
  'public.bon': bonTransmettre,
  'bon.traiter': bonTraiter,
  'essai.ouvrir': essaiOuvrir,
  'contrat.renouveler': renouveler,
  'contrat.resilier': resilier,
  'facture.relancer': relancer,
  'facture.avoir': avoirCreer,
  'paiement.saisir': paiementSaisir,
  'paiement.valider': paiementValider,
  'paiement.rejeter': paiementRejeter,
  'paiement.rembourser': rembourser,
  'abonnement.payer': paiementDeclarerEtablissement,
};
