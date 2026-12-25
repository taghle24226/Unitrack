import { onDocumentCreated, onDocumentWritten } from 'firebase-functions/v2/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { CallableRequest, HttpsError, onCall, onRequest } from 'firebase-functions/v2/https';
import { setGlobalOptions } from 'firebase-functions/v2';
import {
  Action, Ctx, Donnees, TOUS_DROITS, assembler, dans, droitsDe, etab, id, interdit, lireHorloge, membreActif, pf, refus,
} from './noyau';
import { CONTRATS } from './contrats';
import { Contrat, verifierEntree } from './noyau/contrat';
import { balayer, purger, traiter } from './noyau/file';
import { VERSION_API, compter, lectures, pile, pseudonyme, reference, tracer } from './noyau/incident';
import * as facturation from './facturation';
import * as plateforme from './plateforme';
import * as technique from './plateforme/technique';
import * as etablissement from './etablissement';
import * as classes from './pedagogie/classes';
import * as scolarite from './scolarite';
import * as examens from './pedagogie/examens';
import * as heures from './pedagogie/heures';
import * as fichiers from './fichiers';
import * as recrutement from './recrutement';
import * as prestataire from './facturation/prestataire';

setGlobalOptions({ region: 'europe-west1', maxInstances: 20 });

const MODULES = { facturation, plateforme, technique, etablissement, classes, scolarite, examens, heures, fichiers, recrutement };
export const ACTIONS: Record<string, Action> = assembler(MODULES);
const moduleDe = Object.fromEntries(Object.entries(MODULES).flatMap(([m, { actions }]) => Object.keys(actions).map((a) => [a, m])));

export const contratDe = (nom: string): Contrat => {
  const c = ACTIONS[nom]?.contrat ?? CONTRATS[nom];
  if (!c) throw new Error(`Action « ${nom} » sans contrat.`);
  return c;
};
Object.keys(ACTIONS).forEach(contratDe);

/** Dix minutes : au-delà, une opération sensible redemande le mot de passe. */
const RECENT = 10 * 60_000;

/**
 * Point d'entrée unique. Chaque action déclare le droit qu'elle exige dans une
 * table ; ce contrôle est fait ici, une seule fois, avant d'exécuter.
 */
export async function executer(req: Pick<CallableRequest, 'auth' | 'data' | 'rawRequest'>): Promise<unknown> {
  const recu = (req.data ?? {}) as { action?: unknown; version?: unknown; donnees?: Donnees };
  const action = typeof recu.action === 'string' && Object.hasOwn(ACTIONS, recu.action) ? ACTIONS[recu.action] : null;
  if (!action) throw refus('action', 'Action inconnue.', 'not-found');
  const contrat = contratDe(recu.action as string);
  if (typeof recu.version === 'number' && recu.version > contrat.version) {
    throw refus('version', 'Cette application est plus récente que le serveur. Réessayez plus tard.');
  }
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
  // Après les droits : une saisie incorrecte n'apprend rien à un inconnu.
  verifierEntree(contrat, d);
  return (await action.faire(ctx, d)) ?? {};
}

/** Réponse et journal portent la même référence, que l'appel réussisse ou non. */
export const api = onCall((req) => compter(async () => {
  const recu = (req.data ?? {}) as { action?: unknown; reference?: unknown; tentative?: unknown };
  const ref = reference(recu.reference), t0 = Date.now();
  const nom = typeof recu.action === 'string' && Object.hasOwn(ACTIONS, recu.action) ? recu.action : 'inconnue';
  const noter = (code: string, erreur?: unknown) => tracer({
    reference: ref, module: moduleDe[nom] ?? '', action: nom, code, dureeMs: Date.now() - t0,
    tentative: typeof recu.tentative === 'number' && recu.tentative > 0 && recu.tentative < 100 ? recu.tentative : 1,
    version: VERSION_API, lectures: lectures(), acteur: pseudonyme(req.auth?.uid ?? ''), ...(erreur === undefined ? {} : { pile: pile(erreur) }),
  });
  try {
    const r = await executer(req);
    noter('ok');
    return typeof r === 'object' && r !== null && !Array.isArray(r) ? { ...r, _ref: ref } : r;
  } catch (e) {
    const prevu = e instanceof HttpsError;
    // Le détail reste dans les journaux du serveur, jamais chez l'appelant.
    const refusee = prevu ? e : refus('interne', 'Une erreur est survenue. Réessayez.', 'internal');
    const details = (refusee.details ?? {}) as Record<string, unknown>;
    noter(String(details.cle ?? refusee.code), prevu ? undefined : e);
    throw new HttpsError(refusee.code, refusee.message, { ...details, reference: ref });
  }
}));

/** Traite sans attendre ce qui vient d'être déposé ; la minute reprend le reste. */
export const evenement = onDocumentCreated('file_attente/{id}', async (e) => { if (e.data) await traiter(e.data.ref, await lireHorloge()); });
export const file = onSchedule({ schedule: 'every 1 minutes', timeZone: 'Africa/Nouakchott' }, async () => { await balayer(await lireHorloge()); });

/** Départ, suspension ou nouveau rôle : les accès au réseau suivent. */
export const membre = onDocumentWritten('institutions/{inst}/members/{uid}', async (e) => {
  if (recrutement.toucheReseau(e.data?.before.data(), e.data?.after.data())) await recrutement.membreModifie(e.params.inst, e.params.uid, e.id, await lireHorloge());
});

export const fichier = onRequest(fichiers.telecharger);
export const paiementEvenement = onRequest(prestataire.recevoir);
export const quotidien = onSchedule({ schedule: 'every day 03:00', timeZone: 'Africa/Nouakchott' }, async () => {
  const ctx = { uid: 'systeme', email: 'systeme', maintenant: await lireHorloge() } as Ctx;
  await facturation.echeances(ctx);
  await recrutement.quotidien(ctx.maintenant);
  await purger(ctx.maintenant);
});
