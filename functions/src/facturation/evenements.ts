import { FieldValue } from 'firebase-admin/firestore';
import { montantValide } from './argent';
import { activerContrat } from '../etablissement/activation';
import { Ctx, EMULATEUR, empreinte, etab, pf, reserver, transaction, ts } from '../noyau';
import { annee, compteurs } from './commun';
import { appliquer } from './contrats';

// ── Prestataire de paiement ──────────────────────────────────────────────────

export interface EvenementPaiement {
  id: string; type: 'reussi' | 'rembourse' | 'echoue'; transaction: string; factureId: string;
  institutionId: string; beneficiaire: string; montant: number; devise: string;
}

/** Un événement ne fait foi que signé, et concordant sur tous ses champs. */
export async function traiterEvenement(ctx: Ctx, fournisseur: string, beneficiaire: string, ev: EvenementPaiement) {
  return transaction(async (tx) => {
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
