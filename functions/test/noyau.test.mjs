import assert from 'node:assert/strict';
import { test } from 'node:test';
import contrat from '../lib/noyau/contrat.js';
import incident from '../lib/noyau/incident.js';
import noyau from '../lib/noyau/index.js';
import { ruptureContrats } from '../scripts/rupture.mjs';
import { resumer } from '../scripts/metriques.mjs';

const refuse = (f, champ) => assert.throws(f, (e) => e.details.cle === 'invalide' && e.details.champ === champ);

test('une action enregistrée deux fois arrête le démarrage', () => {
  const a = { acces: 'public', faire: async () => {} };
  assert.throws(() => noyau.assembler({ un: { actions: { 'x.y': a } }, deux: { actions: { 'x.y': a } } }), /x\.y.*un et deux/);
  assert.deepEqual(Object.keys(noyau.assembler({ un: { actions: { 'x.y': a } }, deux: { actions: { 'x.z': a } } })), ['x.y', 'x.z']);
});

test('l\'entrée est vérifiée avant l\'action', () => {
  const c = { version: 1, repetition: 'lecture', entree: { nom: 'texte', n: 'entier?', oui: 'booleen?', l: 'objets?', r: 'entiers?' } };
  contrat.verifierEntree(c, { nom: 'a', n: 3, oui: false, l: [{}], r: [1], inconnu: 1 });
  contrat.verifierEntree(c, { nom: 'a', n: null });
  refuse(() => contrat.verifierEntree(c, {}), 'nom');
  refuse(() => contrat.verifierEntree(c, { nom: { $ne: 1 } }), 'nom');
  for (const [k, v] of [['n', 1.5], ['n', '3'], ['oui', 'true'], ['l', {}], ['l', [1]], ['r', ['1']]]) refuse(() => contrat.verifierEntree(c, { nom: 'a', [k]: v }), k);
});

test('référence : gardée si elle est bien formée, remplacée sinon', () => {
  assert.equal(incident.reference('UT-ABCDEFGH'), 'UT-ABCDEFGH');
  for (const v of [undefined, 'UT-abc', 'UT-ABCDEFGH\n{"faux":1}', 'UT-ABCDEFG0', { a: 1 }]) assert.match(incident.reference(v), /^UT-[A-Z2-9]{8}$/);
});

test('la pile ne garde ni message ni chemin personnel', () => {
  const p = incident.pile(new Error('secret de sara@unitrack.test'));
  assert.ok(p.length);
  assert.doesNotMatch(p.join('\n'), /secret|sara|Users/);
  assert.equal(incident.pseudonyme('u1'), incident.pseudonyme('u1'));
  assert.doesNotMatch(incident.pseudonyme('u1'), /u1/);
});

test('métriques : centiles, incidents et lectures', () => {
  const l = (dureeMs, plus = {}) => JSON.stringify({ module: 'm', action: 'a', dureeMs, code: 'ok', nature: 'appel', lectures: 2, ...plus });
  const [r] = resumer([...Array.from({ length: 19 }, (_, i) => l(i + 1)), l(500, { nature: 'incident', code: 'interne', lectures: 90 }), 'pas du json'].join('\n'));
  assert.deepEqual([r.appels, r.p50, r.p95, r.incidents, r.tauxIncident, r.lecturesP50, r.lecturesMax], [20, 10, 19, 1, 5, 2, 90]);
});

test('un contrat ne se rompt pas à version égale', () => {
  const c = (entree, version = 1) => ({ 'x.y': { version, entree } });
  assert.deepEqual(ruptureContrats(c({ a: 'texte' }), c({ a: 'texte?', b: 'entier?' })), []);
  assert.deepEqual(ruptureContrats(c({ a: 'texte' }), c({}, 2)), []);
  assert.equal(ruptureContrats(c({ a: 'texte', b: 'texte', c: 'texte?' }), c({ b: 'entier', c: 'texte', d: 'texte' })).length, 4);
  assert.equal(ruptureContrats(c({}), {}).length, 1);
});
