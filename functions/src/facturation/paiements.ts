import { DocumentData, DocumentSnapshot, FieldValue, Transaction } from 'firebase-admin/firestore';
import { solde } from './argent';
import { activerContrat } from '../etablissement/activation';
import {
  Action, Ctx, Donnees, EMULATEUR, courriel, db, empreinte, etab, id, journaliser, limiter, pf, refus, reserver,
  texte, transaction, ts,
} from '../noyau';
import { deposerJustificatif } from '../fichiers';
import { annee, compteurs, montant } from './commun';
import { appliquer } from './contrats';
import { dossierSuivi } from './demandes';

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
  await transaction(async (tx) => {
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
    return transaction(async (tx) => {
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
    await transaction(async (tx) => {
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
    return transaction(async (tx) => {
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
    return transaction(async (tx) => {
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

export const actions: Record<string, Action> = {
  'public.paiement': paiementDeclarerPublic,
  'facture.relancer': relancer,
  'facture.avoir': avoirCreer,
  'paiement.saisir': paiementSaisir,
  'paiement.valider': paiementValider,
  'paiement.rejeter': paiementRejeter,
  'paiement.rembourser': rembourser,
  'abonnement.payer': paiementDeclarerEtablissement,
};
