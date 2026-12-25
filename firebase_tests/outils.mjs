// Outils communs aux tests et à la démonstration. Uniquement 127.0.0.1 : ce
// fichier ne sait joindre aucun projet Firebase réel.
import { createHmac } from 'node:crypto';

export const HOTE = '127.0.0.1';
const entetes = { 'Content-Type': 'application/json', Authorization: 'Bearer owner' };

export function outils(projet) {
  // Posés par « firebase emulators:exec » ; un parcours sur appareil n'en a pas.
  const { FIREBASE_AUTH_EMULATOR_HOST, FIRESTORE_EMULATOR_HOST, UNITRACK_FONCTIONS } = process.env;
  const AUTH = `http://${FIREBASE_AUTH_EMULATOR_HOST ?? `${HOTE}:9099`}`;
  const FONCTIONS = `http://${UNITRACK_FONCTIONS ?? `${HOTE}:5001`}/${projet}/europe-west1`;
  const FIRESTORE = `http://${FIRESTORE_EMULATOR_HOST ?? `${HOTE}:8080`}`;
  const ADMIN = `${AUTH}/identitytoolkit.googleapis.com/v1/projects/${projet}`;

  async function json(url, corps, methode = 'POST', h = entetes) {
    const r = await fetch(url, { method: methode, headers: h, body: corps === undefined ? undefined : JSON.stringify(corps) });
    const t = await r.text();
    if (!r.ok) throw new Error(`${methode} ${url} : ${r.status} ${t}`);
    return t ? JSON.parse(t) : {};
  }
  const public_ = (methode, corps, v = 'v1') =>
    json(`${AUTH}/identitytoolkit.googleapis.com/${v}/accounts${methode}?key=emulateur`, corps, 'POST', { 'Content-Type': 'application/json' });

  const o = {
    AUTH, FONCTIONS,
    /** Vide Auth, Firestore et Storage des émulateurs. */
    async vider() {
      await json(`${ADMIN}/accounts`.replace('/identitytoolkit.googleapis.com/v1', '/emulator/v1'), undefined, 'DELETE');
      await json(`${FIRESTORE}/emulator/v1/projects/${projet}/databases/(default)/documents`, undefined, 'DELETE');
    },
    async compte(uid, { email = `${uid}@unitrack.test`.toLowerCase(), motDePasse = 'demo1234', telephone } = {}) {
      await json(`${ADMIN}/accounts`, {
        localId: uid, email, password: motDePasse, emailVerified: true,
        ...(telephone ? { mfaInfo: [{ phoneInfo: telephone, displayName: 'Téléphone', enrolledAt: new Date().toISOString() }] } : {}),
      });
      return uid;
    },
    /** Jeton d'une connexion par mot de passe, avec second facteur s'il existe. */
    async connecter(email, motDePasse = 'demo1234') {
      const r = await public_(':signInWithPassword', { email, password: motDePasse, returnSecureToken: true });
      if (r.idToken) return r.idToken;
      const d = await public_('/mfaSignIn:start', {
        mfaPendingCredential: r.mfaPendingCredential, mfaEnrollmentId: r.mfaInfo[0].mfaEnrollmentId, phoneSignInInfo: {},
      }, 'v2');
      const session = d.phoneResponseInfo.sessionInfo;
      const { verificationCodes } = await json(`${AUTH}/emulator/v1/projects/${projet}/verificationCodes`, undefined, 'GET');
      const code = verificationCodes.find((c) => c.sessionInfo === session).code;
      const f = await public_('/mfaSignIn:finalize', { mfaPendingCredential: r.mfaPendingCredential, phoneVerificationInfo: { sessionInfo: session, code } }, 'v2');
      return f.idToken;
    },
    /** Appelle une fonction comme le fait l'application. */
    async appeler(jeton, action, donnees = {}) {
      const r = await fetch(`${FONCTIONS}/api`, {
        method: 'POST', headers: { 'Content-Type': 'application/json', ...(jeton ? { Authorization: `Bearer ${jeton}` } : {}) },
        body: JSON.stringify({ data: { action, donnees } }),
      });
      const c = await r.json().catch(() => ({ error: { message: `HTTP ${r.status}` } }));
      if (c.error) throw Object.assign(new Error(`${action} : ${c.error.message}`), { cle: c.error.details?.cle, statut: c.error.status });
      // La référence change à chaque appel ; technique.test.mjs la vérifie.
      if (c.result) delete c.result._ref;
      return c.result;
    },
    async evenement(ev, { signature, prestataire = 'simulateur' } = {}) {
      const corps = JSON.stringify(ev);
      const r = await fetch(`${FONCTIONS}/paiementEvenement?prestataire=${prestataire}`, {
        method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Signature': signature ?? createHmac('sha256', 'simulateur-local-unitrack').update(corps).digest('hex') }, body: corps,
      });
      return { statut: r.status, ...(await r.json().catch(() => ({}))) };
    },
    telecharger: (billet) => fetch(`${FONCTIONS}/fichier?billet=${encodeURIComponent(billet)}`),
  };
  return o;
}
