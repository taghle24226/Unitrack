// Examens reliés aux cours, aux salles, aux groupes et aux personnes ; heures
// planifiées, assurées, annulées et corrigées.
import assert from 'node:assert/strict';
import { after, before, describe, test } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, query, setDoc, where } from 'firebase/firestore';
import { banc, refuse } from './banc.mjs';

let b;
const U = 'institutions/u';
// Lundi 18 janvier 2027 : un jour ouvré, hors de toute période suspendue.
const examen = (heure, plus = {}) => ({ matiereId: 'algo', session: 'normale', debut: `2027-01-18T${heure}:00.000Z`, minutes: 120, salle: 'A1', surveillantId: 'prof', visible: false, ...plus });
const types = (r) => [r.conflits.map((x) => x.type).sort(), r.avertissements.map((x) => x.type).sort()];
const jour = (n) => new Date(Date.now() + n * 86_400_000).toISOString().slice(0, 10);

before(async () => {
  b = await banc();
  await b.etablissement('u');
  await b.membre('u', 'agent', ['scolarite', 'administrateur']);
  await b.membre('u', 'prof', ['enseignant']);
  await b.membre('u', 'prof2', ['enseignant']);
  await b.membre('u', 'eleve', ['etudiant'], { promoId: 'RSS_L2' });
  for (const [id, nom, enseignantId, promoId] of [['algo', 'Algorithmique', 'prof2', 'RSS_L2'], ['reseau', 'Réseaux', 'prof', 'DSI_L1'], ['bd', 'Bases', 'prof2', 'RSS_L2']]) {
    await b.ecrire(`${U}/matieres/${id}`, { nom, enseignantId, promoId, credits: 3, coefficient: 1 });
  }
  await b.ecrire(`${U}/structures/a1`, { type: 'salle', nom: 'A1', parentId: 'nord', places: 2, active: true });
  await b.ecrire(`${U}/structures/b2`, { type: 'salle', nom: 'B2', parentId: 'sud', places: 0, active: true });
  await b.ecrire(`${U}/edt/DSI_L1`, { estActuelle: true, creneaux: [{ jour: 0, heure: '08:00', fin: '10:00', matiereId: 'reseau', matiere: 'Réseaux', salle: 'B2', type: 'Cours', id: 's1' }] });
  await b.ecrire(`${U}/edt/RSS_L2`, {
    estActuelle: true, creneaux: [
      { jour: 0, heure: '14:00', fin: '16:00', matiereId: 'bd', matiere: 'Bases', salle: 'B2', type: 'TD', id: 's2', groupe: 'TD1' },
      ...[0, 1, 2, 3, 4, 5, 6].map((j) => ({ jour: j, heure: '00:00', fin: '00:30', matiereId: 'bd', matiere: 'Bases', salle: 'B2', type: 'Cours', id: `nuit${j}` })),
    ],
  });
  for (const n of [1, 2, 3]) await b.ecrire(`${U}/inscriptions/M${n}`, { promoId: 'RSS_L2', groupe: n === 1 ? 'TD1' : 'TD2', statut: 'active', matricule: `M${n}` });
});
after(() => b.fermer());

describe('Examens et cours ordinaires', () => {
  const verifier = (e) => b.dans('agent', 'examen.verifier', e);
  test('un cours qui finit à 10 h est compatible avec un examen à 10 h', async () => {
    assert.deepEqual(types(await verifier(examen('10:00'))), [[], ['places']]);
    assert.deepEqual(types(await verifier(examen('09:30'))), [['surveillant-cours'], ['places']]);
    assert.deepEqual(types(await verifier(examen('09:30', { salle: ' b2', surveillantId: 'prof2' })))[0], ['salle-cours']);
  });
  test('le trajet entre deux campus est signalé, sans bloquer', async () => {
    const e = await b.lire(U);
    await b.ecrire(U, { ...e, calendrier: { ...e.calendrier, trajetMinutes: 30 } });
    assert.deepEqual(types(await verifier(examen('10:00'))), [[], ['places', 'trajet']]);
    assert.deepEqual(types(await verifier(examen('10:30'))), [[], ['places']]);
    const r = await b.dans('agent', 'examen.enregistrer', examen('10:00'));
    assert.deepEqual(r.avertissements.map((x) => x.type).sort(), ['places', 'trajet']);
    await b.dans('agent', 'examen.annuler', { id: r.id });
    await b.ecrire(U, e);
  });
  test('un groupe laisse les autres libres', async () => {
    assert.deepEqual(types(await verifier(examen('14:00', { groupe: 'TD2' }))), [[], []]);
    assert.deepEqual(types(await verifier(examen('14:00', { groupe: 'TD1' })))[0], ['promotion-cours']);
    assert.deepEqual(types(await verifier(examen('14:00')))[0], ['promotion-cours']);
  });
  test('suspendre les cours pendant les examens lève le conflit', async () => {
    const e = await b.lire(U);
    await refuse(b.dans('agent', 'examen.enregistrer', examen('14:00')), 'examen-conflit');
    await b.ecrire(U, { ...e, calendrier: { ...e.calendrier, suspensions: [{ du: '2027-01-18', au: '2027-01-29', nom: 'Examens' }] } });
    const r = await b.dans('agent', 'examen.enregistrer', examen('14:00'));
    // Une séance programmée ce jour précis a toujours lieu.
    const edt = await b.lire(`${U}/edt/RSS_L2`);
    await b.ecrire(`${U}/edt/RSS_L2`, { ...edt, creneaux: [...edt.creneaux, { jour: 1, date: '2027-01-19', heure: '09:00', fin: '10:00', matiereId: 'bd', matiere: 'Bases', salle: 'B2', type: 'Cours', id: 'x' }] });
    assert.deepEqual(types(await verifier({ ...examen('09:00'), debut: '2027-01-19T09:00:00.000Z' }))[0], ['promotion-cours']);
    await b.ecrire(`${U}/edt/RSS_L2`, edt);
    await b.dans('agent', 'examen.annuler', { id: r.id });
    await b.ecrire(U, e);
  });
  test('indisponibilité déclarée : signalée, sans motif, lue par l\'équipe seulement', async () => {
    await b.dans('prof', 'indisponibilites.enregistrer', { plages: [{ jour: 0, debut: '10:00', fin: '11:00', motif: 'secret' }] });
    assert.deepEqual(types(await verifier(examen('10:00'))), [[], ['indisponible', 'places']]);
    assert.doesNotMatch(JSON.stringify(await b.lire(`${U}/indisponibilites/prof`)), /secret/);
    await assertSucceeds(getDoc(doc(b.F('prof'), `${U}/indisponibilites/prof`)));
    await assertSucceeds(getDoc(doc(b.F('agent'), `${U}/indisponibilites/prof`)));
    for (const uid of ['prof2', 'eleve']) await assertFails(getDoc(doc(b.F(uid), `${U}/indisponibilites/prof`)));
    await assertFails(setDoc(doc(b.F('prof'), `${U}/indisponibilites/prof`), { plages: [] }));
    await refuse(b.dans('prof', 'indisponibilites.enregistrer', { plages: [{ jour: 0, debut: '11:00', fin: '10:00' }] }), 'horaire');
    await refuse(b.dans('eleve', 'indisponibilites.enregistrer', { plages: [] }), 'interdit');
    await b.dans('prof', 'indisponibilites.enregistrer', { plages: [] });
  });
  test('deux agents en même temps : un seul examen passe', async () => {
    const r = await Promise.allSettled([1, 2, 3].map(() => b.dans('agent', 'examen.enregistrer', examen('16:00'))));
    assert.equal(r.filter((x) => x.status === 'fulfilled').length, 1);
    assert.ok(r.filter((x) => x.status === 'rejected').every((x) => x.reason.cle === 'examen-conflit'));
    await refuse(b.dans('prof', 'examen.verifier', examen('16:00')), 'interdit');
  });
});

describe('Heures d\'enseignement', () => {
  const hier = jour(-1);
  const nuit = `nuit${(new Date(`${hier}T00:00:00Z`).getUTCDay() + 6) % 7}`;
  const declarer = (uid, plus = {}) => b.dans(uid, 'heures.declarer', { promoId: 'RSS_L2', seanceId: nuit, date: hier, statut: 'assuree', ...plus });
  test('seul l\'enseignant de la séance la déclare, une fois passée', async () => {
    const { id } = await declarer('prof2');
    assert.equal(id, `${hier}_RSS_L2_${nuit}`);
    assert.equal((await b.lire(`${U}/heures/${id}`)).minutes, 30);
    assert.equal((await declarer('prof2')).id, id, 'redire la même chose ne crée rien');
    await refuse(declarer('prof'), 'interdit');
    await refuse(declarer('prof2', { seanceId: 'absente' }), 'seance');
    const plusTard = jour(8);
    await refuse(declarer('prof2', { date: plusTard, seanceId: `nuit${(new Date(`${plusTard}T00:00:00Z`).getUTCDay() + 6) % 7}` }), 'seance-avenir');
  });
  test('la scolarité valide ; une correction garde l\'ancienne valeur', async () => {
    const id = `${hier}_RSS_L2_${nuit}`;
    await refuse(b.dans('agent', 'heures.valider', { id, minutes: 20 }), 'motif');
    await b.dans('agent', 'heures.valider', { id, minutes: 20, motif: 'Départ anticipé' });
    const h = await b.lire(`${U}/heures/${id}`);
    assert.deepEqual([h.minutes, h.valide, h.corrections[0].minutes, h.corrections[0].motif], [20, true, 30, 'Départ anticipé']);
    await refuse(declarer('prof2', { statut: 'annulee' }), 'heures-validees');
    await refuse(b.dans('prof2', 'heures.valider', { id }), 'interdit');
  });
  test('chacun ne lit que ses heures', async () => {
    const heures = (uid, ...f) => getDocs(query(collection(b.F(uid), `${U}/heures`), ...f));
    assert.equal((await assertSucceeds(heures('prof2', where('uid', '==', 'prof2')))).size, 1);
    await assertSucceeds(heures('agent'));
    await assertFails(heures('prof2'));
    await assertFails(heures('prof', where('uid', '==', 'prof2')));
    await assertFails(heures('eleve'));
  });
  test('obligation : inconnue tant que personne ne l\'a saisie', async () => {
    assert.equal(await b.lire(`${U}/charges/prof2`), undefined);
    await b.dans('agent', 'charge.contrat', { uid: 'prof2', statut: 'vacataire' });
    assert.equal((await b.lire(`${U}/charges/prof2`)).heures, null, 'vacataire sans volume : rien n\'est supposé');
    await refuse(b.dans('agent', 'charge.contrat', { uid: 'eleve', statut: 'permanent', heures: 10 }), 'enseignant');
    await refuse(b.dans('prof2', 'charge.contrat', { uid: 'prof2', statut: 'permanent', heures: 10 }), 'interdit');
    await assertSucceeds(getDoc(doc(b.F('prof2'), `${U}/charges/prof2`)));
    await assertFails(getDoc(doc(b.F('prof'), `${U}/charges/prof2`)));
  });
});
