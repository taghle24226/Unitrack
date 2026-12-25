import { Action, booleen, choix, db, entier, id, journaliser, refus, texte, transaction, ts, versDate } from '../noyau';
import { attente } from '../noyau/file';
import { boite, config, prevenir, rs } from './modele';

// Vue de la plateforme : des totaux et l'état technique. Ni nom, ni CV, ni
// message, ni offre d'un établissement en particulier.

const etat: Action = {
  acces: { plateforme: 'assistance' },
  contrat: { version: 1, repetition: 'lecture', entree: {} },
  async faire() {
    const n = async (q: FirebaseFirestore.Query) => (await q.count().get()).data().count;
    const [c, abonnes, disponibilites, offres, fils, engagements, etablissements, enAttente, echecs, signalements, aides] = await Promise.all([
      config(), n(rs('profils').where('alertes', '==', true)), n(rs('disponibilites').where('statut', '==', 'publiee')), n(rs('offres').where('statut', '==', 'publiee')), n(rs('fils')),
      n(rs('engagements').where('statut', '==', 'confirme')), n(db.collection('institutions').where('recrutement.actif', '==', true)), n(attente().where('statut', '==', 'attente')), n(attente().where('statut', '==', 'echec')),
      rs('signalements').where('statut', '==', 'ouvert').limit(50).get(), rs('assistance').where('statut', '==', 'ouvert').limit(100).get(),
    ]);
    return {
      config: c, abonnes, disponibilites, offres, fils, engagements, etablissements, enAttente, echecs,
      signalements: signalements.docs.map((s) => ({ id: s.id, motif: s.get('motif'), etablissement: s.get('etablissement'), parCote: s.get('parCote'), le: versDate(s.get('le'))?.toISOString() ?? null })),
      // Le message et ce que la personne a accepté de joindre ; jamais son nom.
      aides: aides.docs.map((a) => ({ id: a.id, message: a.get('message'), parcours: a.get('parcours'), reference: a.get('reference') ?? '', diagnostic: a.get('diagnostic') ?? null, le: versDate(a.get('le'))?.toISOString() ?? null })),
    };
  },
};

const regler: Action = {
  acces: { plateforme: 'proprietaire' },
  contrat: { version: 1, repetition: 'identique', entree: { actif: 'booleen', cvMaxMo: 'entier', cvJours: 'entier' } },
  async faire(ctx, d) {
    const r = { actif: booleen(d, 'actif'), cvMaxMo: entier(d, 'cvMaxMo', 1, 7), cvJours: entier(d, 'cvJours', 30, 1095) };
    const lot = db.batch();
    lot.set(rs('parametres').doc('config'), r, { merge: true });
    journaliser(lot, ctx, 'reseau.reglage', 'config', r);
    await lot.commit();
  },
};

const traiterSignalement: Action = {
  acces: { plateforme: 'assistance' },
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) { await rs('signalements').doc(id(d, 'id')).update({ statut: 'traite', traiteLe: ts(ctx.maintenant) }); },
};

/** Réponse rangée dans la boîte de la personne, une seule fois. */
const repondreAide: Action = {
  acces: { plateforme: 'assistance' },
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', reponse: 'texte' } },
  async faire(ctx, d) {
    const ref = rs('assistance').doc(id(d, 'id')), reponse = texte(d, 'reponse', { max: 1000 });
    await transaction(async (tx) => {
      const a = await tx.get(ref);
      if (!a.exists) throw refus('introuvable', 'Cette demande n\'existe plus.', 'not-found');
      if (a.get('statut') !== 'ouvert') return;
      tx.update(ref, { statut: 'traite', reponse, traiteLe: ts(ctx.maintenant) });
      prevenir(tx, ctx.maintenant, { cle: `aide:${ref.id}`, type: 'aide', lien: { ecran: 'aide', id: ref.id }, uids: [a.get('uid')], detail: { reponse } });
    });
  },
};

/** Marque des avis lus, un par un ou tous. Un état par personne. */
const lire: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte?' } },
  async faire(ctx, d) {
    const refs = d.id ? [boite(ctx.uid).doc(id(d, 'id'))] : (await boite(ctx.uid).where('lu', '==', false).limit(400).get()).docs.map((x) => x.ref);
    const lot = db.batch();
    refs.forEach((r) => lot.update(r, { lu: true }));
    await lot.commit().catch((e: { code?: unknown }) => { if (e.code !== 5) throw e; });
  },
};

/**
 * Demande d'aide depuis n'importe quel écran. Seuls les champs listés partent,
 * et seulement si la personne a accepté ; l'écran les lui montre avant.
 */
const aide: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'cle', entree: { cle: 'texte', message: 'texte', parcours: 'texte', consentement: 'booleen', reference: 'texte?', version: 'texte?', plateforme: 'texte?', ecran: 'texte?' } },
  async faire(ctx, d) {
    const accord = booleen(d, 'consentement');
    const reference = texte(d, 'reference', { max: 20, facultatif: true });
    if (reference && !/^UT-[A-HJ-NP-Z2-9]{8}$/.test(reference)) throw refus('invalide', 'Valeur invalide : reference.', 'invalid-argument');
    const cle = id(d, 'cle');
    await rs('assistance').doc(`${ctx.uid}_${cle}`.slice(0, 200)).set({
      message: texte(d, 'message', { max: 1000 }), parcours: choix(d, 'parcours', ['connexion', 'opportunites', 'messages', 'cv', 'agenda', 'cours', 'autre'] as const), statut: 'ouvert', uid: ctx.uid, le: ts(ctx.maintenant), reference,
      diagnostic: accord ? { version: texte(d, 'version', { max: 30, facultatif: true }), plateforme: texte(d, 'plateforme', { max: 30, facultatif: true }), ecran: texte(d, 'ecran', { max: 80, facultatif: true }).replace(/[A-Za-z0-9_-]{16,}/g, '…') } : null,
    });
    return { id: cle };
  },
};

export const actions: Record<string, Action> = {
  'plateforme.reseau': etat, 'plateforme.reseau.regler': regler, 'plateforme.reseau.signalement': traiterSignalement, 'reseau.lu': lire, 'aide.demander': aide, 'plateforme.aide.repondre': repondreAide,
};
