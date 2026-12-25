import { DocumentData, DocumentReference, FieldValue, Transaction, WriteBatch } from 'firebase-admin/firestore';
import { db, empreinte, plusJours, transaction, ts, versDate } from './index';
import { pile, tracer, VERSION_API } from './incident';

// Événements à traiter après une écriture métier. Ils sont déposés dans la même
// transaction qu'elle : jamais d'annonce sans offre, ni d'offre sans annonce.
// Une panne d'envoi ne fait pas échouer l'écriture ; l'événement est repris.

export const attente = () => db.collection('file_attente');
export const ESSAIS_MAX = 6;
/** Au-delà, un traitement interrompu est repris par un autre. */
const BAIL_S = 90;
const LOTS_PAR_PASSAGE = 40;

/** Une étape bornée. [suite] vaut ce que l'étape précédente a rendu. */
export type Traitement = (donnees: DocumentData, suite: DocumentData | null, maintenant: Date) => Promise<{ suite: DocumentData } | void>;
const traitements = new Map<string, Traitement>();
export function traiterAvec(type: string, t: Traitement) {
  if (traitements.has(type)) throw new Error(`Événement « ${type} » traité deux fois.`);
  traitements.set(type, t);
}

/**
 * [cle] identifie l'événement : le déposer deux fois échoue. [donnees] ne
 * contient que des identifiants, jamais un message ni un fichier.
 */
export function deposer(w: Transaction | WriteBatch, type: string, cle: string, donnees: DocumentData, maintenant: Date, pas = maintenant) {
  (w as WriteBatch).create(attente().doc(empreinte(`${type}:${cle}`).slice(0, 40)), {
    type, donnees, statut: 'attente', essais: 0, suite: null, prochainLe: ts(pas), creeLe: ts(maintenant), bailLe: null,
  });
}

const apres = (d: Date, secondes: number) => ts(new Date(d.getTime() + secondes * 1000));

/** Traite un événement s'il est dû et libre. Rend son nouvel état. */
export async function traiter(ref: DocumentReference, maintenant: Date): Promise<string> {
  const e = await transaction(async (tx) => {
    const d = (await tx.get(ref)).data();
    if (!d || d.statut !== 'attente' || versDate(d.prochainLe)! > maintenant) return null;
    if (d.bailLe && versDate(d.bailLe)! > maintenant) return null;
    tx.update(ref, { bailLe: apres(maintenant, BAIL_S), essais: d.essais + 1 });
    return { ...d, essais: d.essais + 1 } as DocumentData;
  });
  if (!e) return 'rien';
  const t0 = Date.now();
  const noter = (code: string, erreur?: unknown) => tracer({
    reference: ref.id, module: 'file', action: e.type, code, dureeMs: Date.now() - t0, tentative: e.essais, version: VERSION_API, lectures: 0, acteur: '',
    ...(erreur === undefined ? {} : { pile: pile(erreur) }),
  });
  try {
    const t = traitements.get(e.type);
    if (!t) throw new Error('type inconnu');
    let suite = e.suite as DocumentData | null;
    for (let lot = 0; lot < LOTS_PAR_PASSAGE; lot++) {
      const r = await t(e.donnees, suite, maintenant);
      if (!r) {
        await ref.update({ statut: 'fait', faitLe: ts(maintenant), bailLe: null, suite: null });
        noter('ok');
        return 'fait';
      }
      // La progression est gardée : une panne reprend ici, pas au début.
      suite = r.suite;
      await ref.update({ suite, bailLe: apres(maintenant, BAIL_S), essais: 0 });
      e.essais = 0;
    }
    await ref.update({ prochainLe: ts(maintenant), bailLe: null });
    return 'attente';
  } catch (erreur) {
    const definitif = e.essais >= ESSAIS_MAX;
    const code = String((erreur as { code?: unknown })?.code ?? (erreur as Error)?.name ?? 'inconnu').slice(0, 60);
    await ref.update({
      bailLe: null, dernierCode: code, statut: definitif ? 'echec' : 'attente',
      ...(definitif ? { echecLe: ts(maintenant) } : { prochainLe: apres(maintenant, 30 * 2 ** e.essais) }),
    });
    noter(definitif ? 'echec' : 'reprise', erreur);
    return definitif ? 'echec' : 'attente';
  }
}

/** Reprend ce qui est dû. Appelé chaque minute, et par les tests. */
export async function balayer(maintenant: Date, max = 50) {
  const dus = await attente().where('statut', '==', 'attente').where('prochainLe', '<=', ts(maintenant)).orderBy('prochainLe').limit(max).get();
  const bilan: Record<string, number> = {};
  for (const d of dus.docs) {
    const r = await traiter(d.ref, maintenant);
    bilan[r] = (bilan[r] ?? 0) + 1;
  }
  return bilan;
}

/** Une personne relance un échec définitif, une fois la cause corrigée. */
export const relancer = (ref: DocumentReference, maintenant: Date) => transaction(async (tx) => {
  if ((await tx.get(ref)).get('statut') !== 'echec') return false;
  tx.update(ref, { statut: 'attente', essais: 0, prochainLe: ts(maintenant), bailLe: null, dernierCode: FieldValue.delete() });
  return true;
});

/** Les événements traités s'effacent après trente jours. */
export async function purger(maintenant: Date) {
  const vieux = await attente().where('statut', '==', 'fait').where('faitLe', '<', ts(plusJours(maintenant, -30))).limit(400).get();
  const lot = db.batch();
  vieux.docs.forEach((d) => lot.delete(d.ref));
  await lot.commit();
  return vieux.size;
}
