import { createHmac, timingSafeEqual } from 'node:crypto';
import type { Request } from 'firebase-functions/v2/https';
import type { Response } from 'express';
import { EvenementPaiement, traiterEvenement } from './facturation';
import { Ctx, EMULATEUR, lireHorloge } from './noyau';

/**
 * Contrat que devra remplir un prestataire réel. Aucun n'est branché : ni
 * Bankily, ni Masrvi, ni Sedad, faute d'accès marchand et de documentation
 * officielle vérifiés.
 */
export interface PaymentProvider {
  id: string;
  /** Compte marchand attendu dans chaque événement. */
  beneficiaire: string;
  /** Renvoie l'événement si la signature est authentique, sinon `null`. */
  verifier(corps: Buffer, entetes: Record<string, unknown>): EvenementPaiement | null;
}

/** Clé publique de démonstration : sans valeur hors des émulateurs. */
const CLE_SIMULATEUR = 'simulateur-local-unitrack';

class SimulateurLocal implements PaymentProvider {
  id = 'simulateur';
  beneficiaire = 'UNITRACK-DEMO';

  verifier(corps: Buffer, entetes: Record<string, unknown>) {
    const attendue = createHmac('sha256', CLE_SIMULATEUR).update(corps).digest();
    const recue = Buffer.from(String(entetes['x-signature'] ?? ''), 'hex');
    if (recue.length !== attendue.length || !timingSafeEqual(recue, attendue)) return null;
    const e = JSON.parse(corps.toString('utf8')) as EvenementPaiement;
    const textes = [e.id, e.type, e.transaction, e.factureId, e.beneficiaire, e.devise];
    if (textes.some((x) => typeof x !== 'string' || !x || x.length > 200) || typeof e.institutionId !== 'string') return null;
    return /^[\w-]+$/.test(e.factureId) && ['reussi', 'rembourse', 'echoue'].includes(e.type) ? e : null;
  }
}

const PRESTATAIRES: PaymentProvider[] = EMULATEUR ? [new SimulateurLocal()] : [];

/** Seule source d'un paiement automatique : le retour du navigateur ne compte pas. */
export async function recevoir(req: Request, res: Response) {
  const p = PRESTATAIRES.find((x) => x.id === req.query.prestataire);
  if (req.method !== 'POST' || !p) return void res.status(404).end();
  let ev: EvenementPaiement | null = null;
  try {
    ev = p.verifier(req.rawBody, req.headers);
  } catch { /* corps illisible : traité comme non signé */ }
  if (!ev) return void res.status(401).json({ resultat: 'signatureInvalide' });
  const ctx = { uid: `prestataire:${p.id}`, email: '', maintenant: await lireHorloge() } as Ctx;
  res.json(await traiterEvenement(ctx, p.id, p.beneficiaire, ev));
}
