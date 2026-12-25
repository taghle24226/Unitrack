// Longues listes sur les vrais émulateurs : règles, pages, totaux, recherche,
// commentaires sans date et reprise d'un traitement par lots.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, test } from 'node:test';
import { assertFails as refuse, assertSucceeds as accepte, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, doc, documentId, getCountFromServer, getDoc, getDocs, limit, orderBy, query, startAfter, where, writeBatch,
} from 'firebase/firestore';
import { deleteApp, initializeApp } from '../functions/node_modules/firebase-admin/lib/esm/app/index.js';
import { getFirestore } from '../functions/node_modules/firebase-admin/lib/esm/firestore/index.js';
import noyau from '../functions/lib/noyau/index.js';
import recherche from '../functions/lib/noyau/recherche.js';
import { outils } from './outils.mjs';

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
const { completer } = await import('../functions/scripts/recherche.mjs');
const PROJET = 'demo-unitrack', I = 'institutions/longue', N = 1005;
const o = outils(PROJET);
const lire = (f) => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8');
let env, base, fin, app;
const jetons = {};
const F = (uid) => env.authenticatedContext(uid, { email: `${uid}@unitrack.test` }).firestore();
const membre = (uid, roles, plus = {}) => ({
  uid, email: `${uid}@unitrack.test`, prenom: uid, nom: 'Liste', roles, statut: 'actif', droits: [], campus: [], classes: [], cibles: [], campusId: '', ...plus,
});
const num = (i) => String(i).padStart(4, '0');
const ecrire = async (docs) => {
  for (let i = 0; i < docs.length; i += 400) {
    const lot = writeBatch(base);
    for (const [c, d] of docs.slice(i, i + 400)) lot.set(doc(base, c), d);
    await lot.commit();
  }
};
const parcourir = async (q, taille, tri) => {
  const vus = [];
  for (let suite = null, pages = 1; ; pages++) {
    const s = await accepte(getDocs(query(q, ...tri, ...(suite ? [startAfter(suite)] : []), limit(taille))));
    vus.push(...s.docs.map((d) => d.id));
    if (s.size < taille) return { vus, pages };
    suite = s.docs[s.size - 1];
  }
};

before(async () => {
  env = await initializeTestEnvironment({ projectId: PROJET, firestore: { rules: lire('firestore.rules') } });
  await o.vider();
  await new Promise((pret) => { env.withSecurityRulesDisabled((c) => { base = c.firestore(); pret(); return new Promise((r) => { fin = r; }); }); });
  app = initializeApp({ projectId: PROJET }, 'listes');
  await ecrire([
    [I, { nom: 'Université Longue', acces: 'complet', etat: 'actif', devise: 'MRU', fraisActifs: true, calendrier: { fuseau: 'Africa/Nouakchott', debutAnnee: '09-01' } }],
    [`${I}/members/agent`, membre('agent', ['scolarite', 'administrateur'])],
    [`${I}/members/caisse`, membre('caisse', ['finances'])],
    [`${I}/members/nord`, membre('nord', ['finances'], { campus: ['nord'] })],
    [`${I}/members/prof`, membre('prof', ['enseignant'], { classes: ['k'], cibles: ['classe_k'] })],
    [`${I}/members/eleve`, membre('eleve', ['etudiant'], { classes: ['k'], cibles: ['classe_k'] })],
    [`${I}/classes/k`, { nom: 'K', matiereId: 'm', enseignants: ['prof'], archivee: false }],
    [`${I}/classes/k/annonces/a`, { texte: 'A', auteurId: 'prof', publieLe: Timestamp.fromMillis(1000), commentaires: true }],
    ...Array.from({ length: N }, (_, i) => [`${I}/inscriptions/M${num(i)}`, {
      matricule: `M${num(i)}`, prenom: i === 700 ? 'Zaïnab' : 'Élève', nom: `Nom ${num(i % 500)}`, email: `m${i}@unitrack.test`, promoId: i < 5 ? 'RSS_L1' : 'RSS_L2',
      groupe: '', campusId: i % 2 ? 'nord' : 'sud', statut: 'active', uid: '', annee: '2026-2027',
    }]),
    // Dates égales par dizaines, et cinq anciens commentaires sans date.
    ...Array.from({ length: 305 }, (_, i) => [`${I}/classes/k/annonces/a/commentaires/c${num(i)}`, {
      texte: `n${i}`, auteurId: 'eleve', auteurNom: 'eleve Liste', masque: i === 300, ...(i < 5 ? {} : { le: Timestamp.fromMillis(1000 * Math.floor(i / 10)) }),
    }]),
  ]);
  for (const uid of ['caisse', 'nord', 'agent']) { await o.compte(uid); jetons[uid] = await o.connecter(`${uid}@unitrack.test`); }
});
after(async () => { fin?.(); await env.cleanup(); if (app) await deleteApp(app); });

test('1 005 inscriptions : pages complètes, sans doublon, total exact', async () => {
  const q = collection(F('agent'), `${I}/inscriptions`);
  const { vus, pages } = await parcourir(q, 25, [orderBy('nom'), orderBy(documentId())]);
  assert.deepEqual([vus.length, new Set(vus).size, pages], [N, N, 41]);
  assert.equal((await accepte(getCountFromServer(q))).data().count, N);
  // Une délégation de campus ne compte que les siens, et ne peut pas compter le reste.
  await refuse(getCountFromServer(collection(F('nord'), `${I}/inscriptions`)));
  assert.equal((await accepte(getCountFromServer(query(collection(F('nord'), `${I}/inscriptions`), where('campusId', 'in', ['nord']))))).data().count, 502);
  await refuse(getCountFromServer(collection(F('eleve'), `${I}/inscriptions`)));
});

test('recherche : simulation, ajout, reprise et retrait des clés', async () => {
  const db = getFirestore(app);
  const q = (mot) => getDocs(query(collection(F('agent'), `${I}/inscriptions`), where('recherche', 'array-contains', recherche.normaliser(mot)), orderBy('nom'), limit(5)));
  const avant = (await getDoc(doc(base, `${I}/inscriptions/M0700`))).data();
  assert.equal((await completer(db, { institution: 'longue' })).inscriptions.changes, N);
  assert.equal((await q('zainab')).size, 0, 'la simulation n\'écrit rien');
  await completer(db, { institution: 'longue', appliquer: true });
  assert.deepEqual((await q('ZAÏNAB nom')).docs.map((d) => d.id), ['M0700']);
  assert.deepEqual((await q('m0042')).docs.map((d) => d.id), ['M0042']);
  assert.equal((await completer(db, { institution: 'longue', appliquer: true })).inscriptions.changes, 0, 'une reprise ne réécrit rien');
  await completer(db, { institution: 'longue', appliquer: true, retirer: true });
  assert.deepEqual((await getDoc(doc(base, `${I}/inscriptions/M0700`))).data(), avant);
});

test('305 commentaires : ordre stable, modération, anciens sans date', async () => {
  const c = (uid) => collection(F(uid), `${I}/classes/k/annonces/a/commentaires`);
  const tri = [orderBy('le', 'desc'), orderBy(documentId(), 'desc')];
  const { vus } = await parcourir(c('prof'), 50, tri);
  assert.deepEqual(vus, Array.from({ length: 300 }, (_, i) => `c${num(304 - i)}`));
  const eleve = query(c('eleve'), where('masque', '==', false));
  assert.equal((await parcourir(eleve, 50, tri)).vus.includes('c0300'), false);
  await refuse(getDocs(c('eleve')));
  // C'est cet écart qui signale les anciens à relire à part.
  const total = async (q) => (await accepte(getCountFromServer(q))).data().count;
  assert.equal(await total(eleve) - await total(query(eleve, ...tri)), 5);
});

test('échéancier d\'une promotion de 1 000 étudiants, rejoué sans doublon', async () => {
  const creer = (uid, plus = {}) => o.appeler(jetons[uid], 'frais.creer', {
    institutionId: 'longue', cle: 'promo', promoId: 'RSS_L2', libelle: 'Inscription', echeances: [{ date: '2026-10-01', montant: 1000 }], ...plus,
  });
  // Le campus nord d'abord : une première partie seulement est créée.
  assert.equal((await creer('nord')).crees, 500);
  assert.equal((await creer('caisse')).crees, 500, 'la reprise complète ce qui manque');
  assert.equal((await creer('caisse')).crees, 0);
  assert.equal((await getCountFromServer(collection(base, `${I}/frais`))).data().count, 1000);
  await assert.rejects(creer('caisse', { promoId: 'RSS_L9' }), (e) => e.cle === 'echeances');
  const f = (await getDoc(doc(base, `${I}/frais/promo_M0700`))).data();
  assert.ok(f.recherche.includes('zainab'));
});

test('une transaction fermée par le serveur recommence, un refus non', async () => {
  const { transactionFermee } = noyau;
  assert.equal(transactionFermee({ code: 3, message: '3 INVALID_ARGUMENT: Transaction is invalid or closed.' }), true);
  assert.equal(transactionFermee({ code: 3, message: 'The referenced transaction has expired or is no longer valid.' }), true);
  assert.equal(transactionFermee({ code: 3, message: 'Valeur invalide' }), false);
  assert.equal(transactionFermee(new Error('Transaction is invalid or closed')), false);
  assert.equal(transactionFermee(undefined), false);
});

test('suspension des cours : enregistrée, vérifiée, gardée par une ancienne application', async () => {
  const cal = { fuseau: 'Africa/Nouakchott', joursOuvres: [0, 1, 2, 3, 4], debutAnnee: '09-01', semestres: [{ code: 'S1', debut: '09-01', fin: '01-31' }, { code: 'S2', debut: '02-01', fin: '06-30' }], feries: [] };
  const poser = (calendrier) => o.appeler(jetons.agent, 'parametres.enregistrer', { institutionId: 'longue', langue: 'fr', ville: 'Nouakchott', inscriptionEtudiants: 'validation', calendrier });
  const lues = async () => (await getDoc(doc(base, I))).data().calendrier.suspensions;
  const s = [{ du: '2027-01-18', au: '2027-01-29', nom: 'Examens du premier semestre' }];
  await poser({ ...cal, suspensions: s });
  assert.deepEqual(await lues(), s);
  await poser(cal);
  assert.deepEqual(await lues(), s, 'une application qui ignore ce champ ne l\'efface pas');
  await assert.rejects(poser({ ...cal, suspensions: [{ du: '2027-01-29', au: '2027-01-18', nom: 'À l\'envers' }] }), (e) => e.cle === 'periode');
  await poser({ ...cal, suspensions: [] });
  assert.deepEqual(await lues(), []);
});
