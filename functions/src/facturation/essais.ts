import { prixTranche } from './argent';
import { creerEtablissement } from '../etablissement/activation';
import { Action, EMULATEUR, entier, id, pf, plusJours, refus, transaction, ts } from '../noyau';

// ── Essai ────────────────────────────────────────────────────────────────────

/** Autorisé au cas par cas par la plateforme. Gratuit : aucune facture. */
const essaiOuvrir: Action = {
  acces: { plateforme: 'facturation' }, recente: true,
  async faire(ctx, d) {
    return transaction(async (tx) => {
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

export const actions: Record<string, Action> = {
  'essai.ouvrir': essaiOuvrir,
};
