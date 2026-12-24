import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, test } from 'node:test';

process.env.PROJET = 'demo-migration';
const { anneeUniversitaire, executer, planifier } = await import('./migration_notes.mjs');

const note = (id, champs) => ({ id, etudiantId: 'lea', matiereId: 'algo', td: 12, updatedAt: new Date(2026, 10, 3), ...champs });

describe('Migration des notes : plan', () => {
  const matieres = [{ id: 'algo', nom: 'Algorithmique' }];
  const plan = (notes, resultats = []) => planifier({ notes, resultats, matieres });

  test('année universitaire', () => {
    assert.equal(anneeUniversitaire(new Date(2026, 8, 1)), '2026-2027');
    assert.equal(anneeUniversitaire(new Date(2026, 7, 31)), '2025-2026');
  });
  test('une note datée sans ambiguïté est copiée', () => {
    assert.deepEqual(plan([note('algo_lea')]).copier, [{ id: 'algo_lea', cible: 'algo_lea_2026-2027', annee: '2026-2027' }]);
  });
  test('sans date, ou matière déjà publiée une autre année : ambiguë', () => {
    assert.equal(plan([note('algo_lea', { updatedAt: undefined })]).ambigues.length, 1);
    const redoublee = plan([note('algo_lea')], [{ etudiantId: 'lea', anneeUniv: '2025-2026', lignes: [{ matiere: 'Algorithmique' }] }]);
    assert.equal(redoublee.copier.length, 0);
    assert.equal(redoublee.ambigues.length, 1);
  });
  test('relancer la migration ne refait rien', () => {
    const p = plan([note('algo_lea'), note('algo_lea_2026-2027', { anneeUniv: '2026-2027' })]);
    assert.equal(p.copier.length, 0);
    assert.equal(p.dejaFaites.length, 1);
  });
});

describe('Migration des notes : aller et retour sur l’émulateur', () => {
  const base = `http://${process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080'}`;
  const racine = 'projects/demo-migration/databases/(default)/documents';
  const entetes = { 'Content-Type': 'application/json', Authorization: 'Bearer owner' };
  const ecrire = (id, td) => fetch(`${base}/v1/${racine}/notes/${id}`, {
    method: 'PATCH', headers: entetes,
    body: JSON.stringify({ fields: {
      etudiantId: { stringValue: id.split('_')[1] }, matiereId: { stringValue: 'algo' },
      td: { doubleValue: td }, updatedAt: { timestampValue: '2026-11-03T10:00:00Z' },
      ...(id.split('_')[2] && { anneeUniv: { stringValue: id.split('_')[2] } }),
    } }),
  });
  const ids = async () => ((await (await fetch(`${base}/v1/${racine}/notes`, { headers: entetes })).json()).documents ?? [])
    .map((d) => d.name.split('/').pop()).sort();
  const muet = () => {};

  test('simuler n’écrit rien, annuler ne retire que les copies intactes', async () => {
    await fetch(`${base}/emulator/v1/${racine}`, { method: 'DELETE', headers: entetes });
    await ecrire('algo_lea', 12);
    await ecrire('algo_karim', 9);
    await executer('simuler', undefined, muet);
    assert.deepEqual(await ids(), ['algo_karim', 'algo_lea']);
    const fichier = join(mkdtempSync(join(tmpdir(), 'unitrack-')), 'sauvegarde.json');
    await executer('appliquer', fichier, muet);
    assert.deepEqual(await ids(), ['algo_karim', 'algo_karim_2026-2027', 'algo_lea', 'algo_lea_2026-2027']);
    assert.equal(JSON.parse(readFileSync(fichier, 'utf8')).notes.length, 2);
    await ecrire('algo_lea_2026-2027', 15); // saisie faite après la migration
    const { retirees } = await executer('annuler', fichier, muet);
    assert.equal(retirees, 1);
    assert.deepEqual(await ids(), ['algo_karim', 'algo_lea', 'algo_lea_2026-2027']);
  });
});
