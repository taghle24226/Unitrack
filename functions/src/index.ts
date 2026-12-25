import { onSchedule } from 'firebase-functions/v2/scheduler';
import { CallableRequest, HttpsError, onCall, onRequest } from 'firebase-functions/v2/https';
import { setGlobalOptions } from 'firebase-functions/v2';
import {
  Action, Ctx, Donnees, TOUS_DROITS, dans, droitsDe, etab, id, interdit, lireHorloge, membreActif, pf, refus,
} from './noyau';
import * as facturation from './facturation';
import * as plateforme from './plateforme';
import * as etablissement from './etablissement';
import * as classes from './classes';
import * as scolarite from './scolarite';
import * as examens from './examens';
import * as heures from './heures';
import * as fichiers from './fichiers';
import * as prestataire from './prestataire';

setGlobalOptions({ region: 'europe-west1', maxInstances: 20 });

export const ACTIONS: Record<string, Action> = {
  ...facturation.actions, ...plateforme.actions, ...etablissement.actions, ...classes.actions, ...scolarite.actions, ...examens.actions, ...heures.actions, ...fichiers.actions,
};

/** Dix minutes : au-delà, une opération sensible redemande le mot de passe. */
const RECENT = 10 * 60_000;

/**
 * Point d'entrée unique. Chaque action déclare le droit qu'elle exige dans une
 * table ; ce contrôle est fait ici, une seule fois, avant d'exécuter.
 */
export async function executer(req: Pick<CallableRequest, 'auth' | 'data' | 'rawRequest'>): Promise<unknown> {
  const recu = (req.data ?? {}) as { action?: unknown; donnees?: Donnees };
  const action = typeof recu.action === 'string' && Object.hasOwn(ACTIONS, recu.action) ? ACTIONS[recu.action] : null;
  if (!action) throw refus('action', 'Action inconnue.', 'not-found');
  const d = recu.donnees && typeof recu.donnees === 'object' && !Array.isArray(recu.donnees) ? recu.donnees : {};
  const jeton = req.auth?.token;
  const ctx: Ctx = {
    uid: req.auth?.uid ?? '', email: jeton?.email ?? '', emailVerifie: jeton?.email_verified === true, secondFacteur: !!jeton?.firebase?.sign_in_second_factor,
    connecteLe: jeton?.auth_time ? new Date(jeton.auth_time * 1000) : null,
    maintenant: await lireHorloge(), origine: req.rawRequest?.ip ?? '',
    institutionId: '', institution: {}, membre: {}, droits: new Set(),
  };
  const { acces } = action;
  if (acces !== 'public') {
    if (!ctx.uid) throw refus('connexion', 'Connectez-vous pour continuer.', 'unauthenticated');
    if (typeof acces === 'object' && 'plateforme' in acces) {
      const membre = (await pf('equipe').doc(ctx.uid).get()).data();
      const perms: string[] = membre?.actif === true ? membre.permissions ?? [] : [];
      if (!perms.includes('proprietaire') && !perms.includes(acces.plateforme)) throw interdit();
      if (!ctx.secondFacteur) throw refus('second-facteur', 'La console exige une double authentification.', 'permission-denied');
    } else if (typeof acces === 'object') {
      ctx.institutionId = id(d, 'institutionId');
      const [inst, membre] = await Promise.all([etab(ctx.institutionId).get(), dans(ctx.institutionId, 'members').doc(ctx.uid).get()]);
      const m = membre.data();
      if (!inst.exists || !membreActif(m, ctx.maintenant)) throw interdit();
      ctx.institution = inst.data()!;
      ctx.membre = m;
      ctx.droits = droitsDe(m);
      const exiges = Array.isArray(acces.etablissement) ? acces.etablissement : [acces.etablissement];
      if (exiges.length && !exiges.some((x) => TOUS_DROITS.has(x) && ctx.droits.has(x))) throw interdit();
      const ouvert = ctx.institution.acces as string;
      // Aucun motif commercial n'est donné aux étudiants et aux enseignants.
      if (!action.toujours && !(ouvert === 'complet' || (ouvert === 'lectureSeule' && action.lecture))) {
        throw refus(ouvert === 'lectureSeule' ? 'lecture-seule' : 'espace-ferme',
          ouvert === 'lectureSeule' ? 'Cet espace est en lecture seule. Contactez votre administration.' : 'Cet espace est fermé. Contactez votre administration.');
      }
    }
    if (action.recente && (!ctx.connecteLe || Date.now() - ctx.connecteLe.getTime() > RECENT)) {
      throw refus('reconnexion', 'Confirmez votre mot de passe pour continuer.');
    }
  }
  return (await action.faire(ctx, d)) ?? {};
}

export const api = onCall(async (req) => {
  try {
    return await executer(req);
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    // Le détail reste dans les journaux du serveur, jamais chez l'appelant.
    console.error('api', (req.data as { action?: string })?.action, e);
    throw refus('interne', 'Une erreur est survenue. Réessayez.', 'internal');
  }
});

export const fichier = onRequest(fichiers.telecharger);
export const paiementEvenement = onRequest(prestataire.recevoir);
export const quotidien = onSchedule({ schedule: 'every day 03:00', timeZone: 'Africa/Nouakchott' }, async () => {
  const ctx = { uid: 'systeme', email: 'systeme', maintenant: await lireHorloge() } as Ctx;
  await facturation.echeances(ctx);
});
