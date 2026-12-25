import { DocumentData } from 'firebase-admin/firestore';
import { Ligne, montantValide, prixTranche, totalLignes, Tarif } from './argent';
import { activerContrat } from '../etablissement/activation';
import {
  Action, Donnees, EMULATEUR, booleen, choix, courriel, date, entier, etab, id, journaliser, limiter, objets,
  pf, plusJours, refus, reserver, texte, textes, transaction, ts, versDate,
} from '../noyau';
import { deposerJustificatif } from '../fichiers';
import { annee, compteurs, montant } from './commun';
import { emettre } from './contrats';
import { dossierSuivi } from './demandes';
import { DEMARRAGES, MODULES, RETARDS } from './offres';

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
    return transaction(async (tx) => {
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
    return transaction(async (tx) => {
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
    await transaction(async (tx) => {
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
    return transaction(async (tx) => {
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

export const actions: Record<string, Action> = {
  'public.devis': devisRepondre,
  'devis.creer': devisCreer,
  'public.bon': bonTransmettre,
  'bon.traiter': bonTraiter,
};
