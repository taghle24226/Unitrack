import { deviseConnue, montantValide, Tarif } from './argent';
import {
  Action, Donnees, EMULATEUR, booleen, choix, entier, id, journaliser, objets, pf, refus, texte, textes,
  transaction, ts,
} from '../noyau';
import { montant } from './commun';

// ── Offres ───────────────────────────────────────────────────────────────────

export const MODULES = ['finances', 'rapports', 'automatisations', 'multicampus', 'assistance'] as const;

/**
 * Effet d'un retard de paiement, écrit au contrat. « continuite » : l'accès
 * reste complet, les responsables sont prévenus et le propriétaire décide.
 * « lectureSeule » : consultation et export seulement après la grâce.
 */
export const RETARDS = ['continuite', 'lectureSeule'] as const;
/** Un établissement public peut démarrer sur bon de commande, payé après. */
export const DEMARRAGES = ['paiement', 'bonCommande'] as const;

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

/** Une version publiée ne change plus : une modification en crée une nouvelle. */
const offreEnregistrer: Action = {
  acces: { plateforme: 'offres' }, recente: true,
  async faire(ctx, d) {
    const ref = pf('offres').doc(id(d, 'offreId'));
    const tarif = lireTarif(d);
    const modules = textes(d, 'modules').filter((m) => MODULES.includes(m as never));
    const quotas = { campus: entier(d, 'campusMax', 1, 1000, 1), stockageMo: entier(d, 'stockageMo', 100, 10_000_000, 5000) };
    return transaction(async (tx) => {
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

export const actions: Record<string, Action> = {
  'public.offres': offresPubliques,
  'offre.enregistrer': offreEnregistrer,
  'offre.visibilite': offreRetirer,
};
