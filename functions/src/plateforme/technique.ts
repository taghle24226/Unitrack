import { Action, EMULATEUR, id, journaliser, refus, versDate, db } from '../noyau';
import { attente, relancer } from '../noyau/file';

// État technique, distinct du journal métier : des nombres et des codes, jamais
// le contenu d'un événement.

const etat: Action = {
  acces: { plateforme: 'assistance' },
  contrat: { version: 1, repetition: 'lecture', entree: {} },
  async faire(ctx) {
    const nombre = async (statut: string) => (await attente().where('statut', '==', statut).count().get()).data().count;
    const [enAttente, echecs, plusAncien, derniers] = await Promise.all([
      nombre('attente'), nombre('echec'),
      attente().where('statut', '==', 'attente').orderBy('prochainLe').limit(1).get(),
      attente().where('statut', '==', 'echec').orderBy('echecLe', 'desc').limit(50).get(),
    ]);
    const depuis = versDate(plusAncien.docs[0]?.get('prochainLe'));
    return {
      enAttente, echecs, retardMinutes: depuis && depuis < ctx.maintenant ? Math.round((ctx.maintenant.getTime() - depuis.getTime()) / 60_000) : 0,
      liste: derniers.docs.map((d) => ({ id: d.id, type: d.get('type'), code: d.get('dernierCode') ?? '', le: versDate(d.get('echecLe'))?.toISOString() ?? '' })),
    };
  },
};

const relance: Action = {
  acces: { plateforme: 'assistance' },
  contrat: { version: 1, repetition: 'refusee', entree: { id: 'texte' } },
  async faire(ctx, d) {
    const ref = attente().doc(id(d, 'id'));
    if (!await relancer(ref, ctx.maintenant)) throw refus('introuvable', 'Cet événement n\'est pas en échec.', 'not-found');
    const lot = db.batch();
    journaliser(lot, ctx, 'technique.relance', ref.id);
    await lot.commit();
  },
};

/** Provoque une erreur inattendue, pour essayer le diagnostic de bout en bout. */
const incident: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: { texte: 'texte?' } },
  async faire(ctx, d) {
    if (!EMULATEUR) throw refus('demo', 'Réservé aux émulateurs.', 'permission-denied');
    throw new Error(`Incident contrôlé pour ${ctx.email} : ${String(d.texte ?? '')}`);
  },
};

export const actions: Record<string, Action> = { 'plateforme.technique': etat, 'plateforme.relancer': relance, 'diagnostic.incident': incident };
