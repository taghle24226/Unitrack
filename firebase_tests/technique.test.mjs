// Référence d'incident de bout en bout, et file d'événements : déduplication,
// reprise après arrêt, abandon après plusieurs essais.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { after, before, test } from 'node:test';
import { assertFails } from '@firebase/rules-unit-testing';
import { doc, getDoc } from 'firebase/firestore';
import { banc, refuse } from './banc.mjs';

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.GCLOUD_PROJECT ??= 'demo-unitrack';
const file = (await import('../functions/lib/noyau/file.js')).default;
const { db } = (await import('../functions/lib/noyau/index.js')).default;
let b;
const brut = async (uid, corps) => {
  const r = await fetch(`${b.o.FONCTIONS}/api`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${b.jetons[uid]}` }, body: JSON.stringify({ data: corps }) });
  return r.json();
};
before(async () => {
  b = await banc();
  await b.etablissement('u');
  await b.membre('u', 'agent', ['administrateur', 'scolarite']);
});
after(() => b.fermer());

test('un incident se retrouve par sa référence, sans donnée privée', async () => {
  const reference = 'UT-ABCD2345';
  const r = await brut('agent', { action: 'diagnostic.incident', reference, tentative: 2, donnees: { texte: 'Contenu confidentiel' } });
  assert.deepEqual(r.error.details, { cle: 'interne', reference });
  assert.doesNotMatch(JSON.stringify(r), /confidentiel|agent@/);
  const journal = process.env.UNITRACK_JOURNAL;
  assert.ok(journal, 'UNITRACK_JOURNAL est posé par npm test');
  const texte = readFileSync(journal, 'utf8');
  assert.doesNotMatch(texte, /confidentiel|@unitrack\.test|Bearer|eyJ/);
  const l = texte.split('\n').filter(Boolean).map((x) => JSON.parse(x)).find((x) => x.reference === reference);
  assert.deepEqual([l.nature, l.module, l.action, l.code, l.tentative], ['incident', 'technique', 'diagnostic.incident', 'interne', 2]);
  assert.match(l.pile[0], /plateforme\/technique\.js/);
  const sortie = execFileSync('node', ['../tool/diagnostic.mjs', reference, journal], { encoding: 'utf8' });
  assert.match(sortie, /functions\/src\/plateforme\/technique\.ts/);
  assert.match(sortie, /firebase_tests\/technique\.test\.mjs/);
});

test('succès et refus portent aussi leur référence', async () => {
  const ok = await brut('agent', { action: 'public.offres', reference: 'UT-KLMN2345' });
  assert.equal(ok.result._ref, 'UT-KLMN2345');
  const ko = await brut('agent', { action: 'absente', reference: '<script>' });
  assert.match(ko.error.details.reference, /^UT-[A-Z2-9]{8}$/);
  assert.equal(ko.error.details.cle, 'action');
  await refuse(b.dans('agent', 'heures.valider', { id: { $gt: '' } }), 'invalide');
  assert.equal((await brut('agent', { action: 'public.offres', version: 9 })).error.details.cle, 'version');
});

const T0 = new Date('2027-01-01T08:00:00Z');
const plus = (s) => new Date(T0.getTime() + s * 1000);
const deposer = async (type, cle, donnees = {}) => {
  const lot = db.batch();
  // Dans l'avenir pour le déclencheur : le test mène seul le traitement.
  file.deposer(lot, type, cle, donnees, T0, new Date('2027-01-01T08:00:00Z'));
  await lot.commit();
  return (await file.attente().where('type', '==', type).get()).docs.find((d) => JSON.stringify(d.get('donnees')) === JSON.stringify(donnees)).ref;
};

test('un événement déposé deux fois n\'existe qu\'une fois', async () => {
  file.traiterAvec('essai.simple', async () => {});
  const ref = await deposer('essai.simple', 'a');
  await assert.rejects(deposer('essai.simple', 'a'));
  const r = await Promise.all([1, 2, 3].map(() => file.traiter(ref, T0)));
  assert.deepEqual(r.sort(), ['fait', 'rien', 'rien'], 'trois traitements en même temps : un seul agit');
  assert.equal(await file.traiter(ref, plus(9999)), 'rien');
  await assertFails(getDoc(doc(b.F('agent'), `file_attente/${ref.id}`)));
});

test('un traitement interrompu reprend où il en était', async () => {
  const vus = [];
  let panne = true;
  file.traiterAvec('essai.lots', async (_, suite) => {
    const n = suite?.n ?? 0;
    if (n === 3 && panne) { panne = false; throw Object.assign(new Error('réseau de sara@x'), { code: 'UNAVAILABLE' }); }
    vus.push(n);
    return n < 5 ? { suite: { n: n + 1 } } : undefined;
  });
  const ref = await deposer('essai.lots', 'a');
  assert.equal(await file.traiter(ref, T0), 'attente');
  assert.deepEqual([(await ref.get()).get('suite'), (await ref.get()).get('dernierCode')], [{ n: 3 }, 'UNAVAILABLE']);
  assert.equal(await file.traiter(ref, plus(1)), 'rien', 'pas avant le délai');
  assert.equal(await file.traiter(ref, plus(600)), 'fait');
  assert.deepEqual(vus, [0, 1, 2, 3, 4, 5]);
});

test('six échecs, puis une file consultable et une relance', async () => {
  let bon = false;
  file.traiterAvec('essai.panne', async () => { if (!bon) throw new Error('non'); });
  const ref = await deposer('essai.panne', 'a');
  let t = 0;
  const etats = [];
  for (let i = 0; i < 6; i++) { etats.push(await file.traiter(ref, plus(t))); t += 4000; }
  assert.deepEqual(etats, ['attente', 'attente', 'attente', 'attente', 'attente', 'echec']);
  assert.equal(await file.traiter(ref, plus(t)), 'rien');
  assert.equal(await file.relancer(ref, plus(t)), true);
  assert.equal(await file.relancer(ref, plus(t)), false);
  bon = true;
  assert.equal((await file.balayer(plus(t))).fait, 1);
  assert.ok(await file.purger(new Date('2027-03-01T00:00:00Z')) >= 3);
});
