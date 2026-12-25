import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import c from '../lib/recrutement/creneaux.js';
import k from '../lib/recrutement/correspondance.js';

const NKC = 'Africa/Nouakchott', PARIS = 'Europe/Paris';
const seg = (plages, du = '2027-01-04', au = '2027-03-26', exceptions = []) => c.segments({ du, au, plages, exceptions });
const annonce = (libres, plus = {}) => ({ disciplines: ['info.reseaux'], niveaux: ['L3'], ville: 'Nouakchott', modalite: ['presentiel'], langues: ['fr'], libres, fuseau: NKC, ...plus });

test('exemple de la mission : mardi 14-18 et mardi 15-17 ont deux heures communes', () => {
  const r = k.rapprocher(annonce(seg([{ jour: 1, debut: '15:00', fin: '17:00' }])), annonce(seg([{ jour: 1, debut: '14:00', fin: '18:00' }])), NKC);
  assert.deepEqual(r.creneaux.map(({ jour, debut, fin, fois }) => [jour, debut, fin, fois]), [[1, '15:00', '17:00', 12]]);
  assert.equal(r.minutesParSemaine, 120);
  assert.deepEqual([r.disciplines, r.aConfirmer], [['info.reseaux'], []]);
});

test('après réservation de 16-18, seul 14-16 reste proposé', () => {
  const libres = seg([{ jour: 1, debut: '14:00', fin: '18:00' }]);
  assert.deepEqual(c.soustraire(libres, seg([{ jour: 1, debut: '16:00', fin: '18:00' }])).map((s) => [s.debut, s.fin]), [['14:00', '16:00']]);
  // Mission plus courte : la plage entière revient ensuite.
  const r = c.soustraire(libres, seg([{ jour: 1, debut: '15:00', fin: '16:00' }], '2027-02-01', '2027-02-28'));
  assert.deepEqual(r.map((s) => [s.du, s.au, s.debut, s.fin]), [
    ['2027-01-04', '2027-01-31', '14:00', '18:00'], ['2027-02-01', '2027-02-28', '14:00', '15:00'],
    ['2027-02-01', '2027-02-28', '16:00', '18:00'], ['2027-03-01', '2027-03-26', '14:00', '18:00'],
  ]);
});

test('soustraction : le total des heures libres est exact', () => {
  const total = (s) => c.occurrences(s, NKC).reduce((n, o) => n + (o.fin - o.debut) / 3_600_000, 0);
  const libres = seg([{ jour: 1, debut: '08:00', fin: '12:00' }, { jour: 3, debut: '14:00', fin: '18:00' }, { date: '2027-01-23', debut: '09:00', fin: '12:00' }], '2027-01-04', '2027-03-26', ['2027-02-02']);
  for (const pris of [
    seg([{ jour: 1, debut: '10:00', fin: '14:00' }], '2027-01-10', '2027-02-20', ['2027-01-19']),
    seg([{ date: '2027-01-12', debut: '09:00', fin: '10:00' }, { date: '2027-01-23', debut: '08:00', fin: '10:00' }]),
    seg([{ jour: 0, debut: '08:00', fin: '18:00' }]),
    seg([{ jour: 3, debut: '08:00', fin: '20:00' }]),
  ]) {
    const commun = c.communs(c.occurrences(libres, NKC), c.occurrences(pris, NKC)).reduce((n, o) => n + (o.fin - o.debut) / 3_600_000, 0);
    const reste = c.soustraire(libres, pris);
    assert.equal(total(reste), total(libres) - commun);
    assert.equal(c.communs(c.occurrences(reste, NKC), c.occurrences(pris, NKC)).length, 0);
  }
});

test('bout à bout n\'est pas commun ; une exception supprime la date', () => {
  assert.equal(c.communs(c.occurrences(seg([{ jour: 1, debut: '08:00', fin: '10:00' }]), NKC), c.occurrences(seg([{ jour: 1, debut: '10:00', fin: '12:00' }]), NKC)).length, 0);
  assert.ok(!c.occurrences(seg([{ jour: 1, debut: '08:00', fin: '10:00' }], '2027-01-04', '2027-02-01', ['2027-01-12']), NKC).some((o) => o.cle === '2027-01-12'));
});

test('deux fuseaux : l\'heure commune suit le changement d\'heure de Paris', () => {
  const nkc = annonce(seg([{ jour: 1, debut: '14:00', fin: '16:00' }], '2027-03-15', '2027-04-10'));
  const paris = annonce(seg([{ jour: 1, debut: '16:00', fin: '18:00' }], '2027-03-15', '2027-04-10'), { fuseau: PARIS });
  // Avant le 28 mars, 16 h à Paris = 15 h ; après, 14 h.
  assert.deepEqual(k.rapprocher(nkc, paris, NKC).creneaux.map((m) => [m.debut, m.fin, m.fois]), [['14:00', '16:00', 2], ['15:00', '16:00', 2]]);
  const pris = c.dansFuseau(paris.libres, PARIS, NKC);
  assert.deepEqual(pris.map((s) => [s.date, s.debut]), [['2027-03-16', '15:00'], ['2027-03-23', '15:00'], ['2027-03-30', '14:00'], ['2027-04-06', '14:00']]);
});

test('disciplines : spécialité, domaine entier, autre domaine', () => {
  const cles = k.clesEnseignant;
  assert.ok(k.disciplinesCommunes(['info'], cles(['info.reseaux'])).length);
  assert.ok(k.disciplinesCommunes(['info.reseaux'], cles(['info'])).length);
  assert.equal(k.disciplinesCommunes(['info.reseaux'], cles(['info.bd'])).length, 0);
  assert.equal(k.disciplinesCommunes(['info.reseaux'], cles(['gestion.compta'])).length, 0);
});

test('rien n\'est écarté : ce qui manque est à confirmer', () => {
  const r = k.rapprocher(annonce([], { ville: 'Rosso', langues: ['ar'] }), annonce(seg([{ jour: 1, debut: '14:00', fin: '18:00' }]), { niveaux: ['M1'], modalite: ['distance'] }), NKC);
  assert.deepEqual(r.aConfirmer, ['horaires', 'niveau', 'ville', 'modalite', 'langue']);
});

test('séances d\'une mission : mêmes dates que l\'application', () => {
  const v = JSON.parse(readFileSync(new URL('../../test/donnees/missions.json', import.meta.url), 'utf8'));
  for (const m of v.missions) {
    assert.deepEqual(c.occurrences(c.segments(m), m.fuseau).map((o) => [o.cle, new Date(o.debut).toISOString(), new Date(o.fin).toISOString()]), m.seances, m.nom);
  }
});
