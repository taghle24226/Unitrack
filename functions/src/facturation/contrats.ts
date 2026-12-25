import { DocumentData, Transaction } from 'firebase-admin/firestore';
import { Ligne, solde, statutFacture, totalLignes } from './argent';
import { accesPour } from '../etablissement/activation';
import {
  Action, Ctx, EMULATEUR, courriel, etab, id, journaliser, pf, plusJours, refus, reserver, texte, transaction,
  ts, versDate,
} from '../noyau';
import { annee, compteurs } from './commun';

// ── Factures ─────────────────────────────────────────────────────────────────

/** Lit le compteur : à appeler avant toute écriture de la transaction. */
export async function emettre(tx: Transaction, ctx: Ctx, contratId: string, c: DocumentData, objet: 'initiale' | 'renouvellement') {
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
  return transaction(async (tx) => {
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
    await transaction(async (tx) => {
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
export const appliquer = (f: DocumentData, delta: Partial<Record<'paye' | 'credite' | 'rembourse', number>>) => {
  const n = {
    total: f.total as number, credite: f.credite + (delta.credite ?? 0),
    paye: f.paye + (delta.paye ?? 0), rembourse: f.rembourse + (delta.rembourse ?? 0),
  };
  return { ...n, solde: solde(n), statut: statutFacture(n) };
};

export const actions: Record<string, Action> = {
  'contrat.renouveler': renouveler,
  'contrat.resilier': resilier,
};
