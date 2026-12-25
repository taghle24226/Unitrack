// Banc commun des suites : émulateurs vidés, base sans règles, comptes et
// sessions fictifs. Un seul établissement, « u », sauf indication contraire.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc } from 'firebase/firestore';
import { outils } from './outils.mjs';

export const PROJET = 'demo-unitrack';
const lire = (f) => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8');

export async function banc({ storage = false } = {}) {
  const o = outils(PROJET), jetons = {};
  const env = await initializeTestEnvironment({
    projectId: PROJET, firestore: { rules: lire('firestore.rules') }, ...(storage ? { storage: { rules: lire('storage.rules') } } : {}),
  });
  await o.vider();
  let base, fin;
  await new Promise((pret) => { env.withSecurityRulesDisabled((c) => { base = c.firestore(); pret(); return new Promise((r) => { fin = r; }); }); });
  const b = {
    o, env, base, jetons,
    F: (uid) => env.authenticatedContext(uid, { email: `${uid}@unitrack.test`.toLowerCase() }).firestore(),
    ecrire: (chemin, d) => setDoc(doc(base, chemin), d),
    lire: async (chemin) => (await getDoc(doc(base, chemin))).data(),
    async etablissement(id, plus = {}) {
      await b.ecrire(`institutions/${id}`, {
        nom: `Université ${id.toUpperCase()}`, ville: 'Nouakchott', acces: 'complet', etat: 'actif', devise: 'MRU', modules: [], fraisActifs: false, langue: 'fr',
        inscriptionEtudiants: 'validation', quotas: { etudiants: 5000, campus: 5 },
        calendrier: {
          fuseau: 'Africa/Nouakchott', joursOuvres: [0, 1, 2, 3, 4], debutAnnee: '09-01', feries: [], suspensions: [],
          semestres: [{ code: 'S1', debut: '09-01', fin: '01-31' }, { code: 'S2', debut: '02-01', fin: '06-30' }],
        },
        ...plus,
      });
    },
    async membre(inst, uid, roles, plus = {}) {
      if (!jetons[uid]) {
        await o.compte(uid);
        jetons[uid] = await o.connecter(`${uid}@unitrack.test`.toLowerCase());
        await b.ecrire(`users/${uid}`, { prenom: uid, nom: 'Test', email: `${uid}@unitrack.test`.toLowerCase() });
      }
      await b.ecrire(`institutions/${inst}/members/${uid}`, {
        uid, email: `${uid}@unitrack.test`.toLowerCase(), prenom: uid, nom: 'Test', roles, statut: 'actif', droits: [], campus: [], classes: [], cibles: [], campusId: '', ...plus,
      });
    },
    /** Appel au nom de [uid], comme l'application. */
    dans: (uid, action, d = {}, institutionId = 'u') => o.appeler(jetons[uid] ?? null, action, { institutionId, ...d }),
    async fermer() { fin?.(); await env.cleanup(); },
  };
  return b;
}
export const refuse = (p, cle) => p.then(() => { throw new Error(`Accepté au lieu d'être refusé (${cle})`); }, (e) => { if (e.cle !== cle) throw e; });
