// Règles pures, sans émulateur : npm --prefix functions test
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';
import conflits from '../lib/pedagogie/conflits.js';
import h from '../lib/noyau/horaires.js';

const v = JSON.parse(readFileSync(new URL('../../test/donnees/horaires.json', import.meta.url), 'utf8'));
const t = (s) => Date.parse(s);

describe('horaires', () => {
  test('séances tenues : mêmes résultats que l\'application', () => {
    for (const c of v.cas) {
      const debut = h.instant(c.jour, '00:00', c.fuseau);
      const fin = h.instant(h.jourSuivant(c.jour), '00:00', c.fuseau) - 1;
      const r = h.seancesEntre(v.creneaux, v.calendrier, c.fuseau, { debut, fin });
      assert.deepEqual(r.map((x) => [x.seance.id, new Date(x.debut).toISOString()]), c.seances, c.jour);
    }
  });
  test('un instant suit le changement d\'heure', () => {
    assert.equal(h.instant('2026-03-29', '01:30', 'Europe/Paris'), t('2026-03-29T00:30:00Z'));
    assert.equal(h.instant('2026-03-29', '04:00', 'Europe/Paris'), t('2026-03-29T02:00:00Z'));
    assert.deepEqual(h.jourLocal(t('2026-12-31T23:30:00Z'), 'Europe/Paris'), { cle: '2027-01-01', jour: 4, minutes: 30 });
    assert.deepEqual(h.jourLocal(t('2026-12-31T23:30:00Z'), 'Africa/Nouakchott'), { cle: '2026-12-31', jour: 3, minutes: 1410 });
  });
  test('bout à bout est compatible, sauf trajet', () => {
    const a = { debut: 0, fin: 60 }, b = { debut: 60, fin: 90 };
    assert.equal(h.chevauche(a, b), false);
    assert.equal(h.chevauche(a, b, 1), true);
    assert.equal(h.chevauche(a, { debut: 59, fin: 70 }), true);
  });
});

describe('conflits d\'un examen', () => {
  const de = (debut, fin, plus = {}) => ({
    nature: 'cours', libelle: 'Réseaux', debut: t(`2027-01-18T${debut}:00Z`), fin: t(`2027-01-18T${fin}:00Z`), salle: 'B2', promoId: 'P', groupe: '', personnes: ['prof'], ...plus,
  });
  const examen = de('10:00', '12:00', { nature: 'examen', salle: 'A1' });
  const contexte = { campus: (s) => ({ A1: 'nord', B2: 'sud', N9: 'nord' })[s] ?? '', trajetMinutes: 30, indisponibilites: [], jourFerie: null, jourOuvre: true, places: 0, effectif: 0 };
  const types = (autres, plus = {}, e = examen) => {
    const r = conflits.analyser(e, autres, { ...contexte, ...plus });
    return [r.conflits.map((x) => x.type), r.avertissements.map((x) => x.type)];
  };
  test('un cours qui finit à l\'heure pile est compatible, au trajet près', () => {
    assert.deepEqual(types([de('08:00', '10:00')]), [[], ['trajet']]);
    assert.deepEqual(types([de('08:00', '10:00')], { trajetMinutes: 0 }), [[], []]);
    assert.deepEqual(types([de('08:00', '09:30')]), [[], []]);
    assert.deepEqual(types([de('08:00', '10:00', { salle: 'N9' })]), [[], []], 'même campus');
    assert.deepEqual(types([de('08:00', '10:00', { salle: 'inconnue' })]), [[], []], 'campus inconnu : rien n\'est supposé');
  });
  test('salle, promotion et surveillant sont des conflits distincts', () => {
    assert.deepEqual(types([de('11:00', '13:00', { salle: ' a1 ' })])[0], ['salle-cours', 'promotion-cours', 'surveillant-cours']);
    assert.deepEqual(types([de('11:00', '13:00', { promoId: 'Q', personnes: [] })])[0], []);
  });
  test('deux groupes différents peuvent travailler en même temps', () => {
    const e = { ...examen, groupe: 'TD1' };
    const c = (groupe) => de('10:00', '11:00', { groupe, personnes: [] });
    assert.deepEqual(types([c('TD2')], {}, e)[0], []);
    assert.deepEqual(types([c('td1')], {}, e)[0], ['promotion-cours']);
    assert.deepEqual(types([c('')], {}, e)[0], ['promotion-cours']);
  });
  test('ce qui se discute reste un avertissement', () => {
    assert.deepEqual(types([], { indisponibilites: [{ debut: examen.debut, fin: examen.debut + 1 }], places: 20, effectif: 30, jourFerie: '' }),
      [[], ['indisponible', 'ferie', 'places']]);
    assert.deepEqual(types([], { jourOuvre: false }, { ...examen, personnes: [] }), [[], ['jour-ferme', 'sans-surveillant']]);
  });
});
