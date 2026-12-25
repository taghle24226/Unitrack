#!/usr/bin/env node
// Tests d'un seul module, application et serveur en même temps.
//   node tool/module.mjs recrutement
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

/** [tests Flutter, suites sur émulateurs] */
export const MODULES = {
  connexion: [['test/unit/routes_test.dart', 'test/widget/ecrans_test.dart'], ['regles']],
  etablissements: [['test/widget/plateforme_test.dart', 'test/regression/agenda_etablissement_test.dart'], ['plateforme']],
  notes: [['test/unit/calcul_test.dart', 'test/unit/publication_test.dart', 'test/unit/periode_test.dart'], ['regles']],
  facturation: [['test/widget/plateforme_test.dart'], ['plateforme']],
  pedagogie: [['test/unit/heures_test.dart', 'test/unit/charge_test.dart', 'test/widget/examens_test.dart'], ['pedagogie']],
  messagerie: [['test/regression/listes_longues_test.dart'], ['regles']],
  listes: [['test/unit/listes_test.dart', 'test/regression/listes_longues_test.dart'], ['listes']],
  recrutement: [['test/unit/reseau_test.dart', 'test/widget/recrutement_test.dart'], ['recrutement']],
  technique: [['test/unit/miroirs_test.dart', 'test/widget/incident_test.dart'], ['technique', 'recrutement_charge']],
};

const racine = fileURLToPath(new URL('..', import.meta.url));
const lancer = (nom, commande, args) => new Promise((fin) => {
  let sortie = '';
  const p = spawn(commande, args, { cwd: racine });
  for (const flux of [p.stdout, p.stderr]) flux.on('data', (d) => { sortie += d; });
  p.on('error', (e) => fin({ nom, code: 1, sortie: e.message }));
  p.on('close', (code) => fin({ nom, code, sortie }));
});

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const module = MODULES[process.argv[2]];
  if (!module) { console.error(`Modules : ${Object.keys(MODULES).join(', ')}`); process.exit(2); }
  const [flutter, suites] = module;
  const r = await Promise.all([
    lancer('Application', 'flutter', ['test', ...flutter]),
    lancer('Serveur', 'npm', ['--prefix', 'firebase_tests', 'test', '--', ...suites]),
  ]);
  for (const x of r) {
    if (x.code) console.log(x.sortie);
    const total = x.sortie.match(/^Total : .*$/m)?.[0] ?? x.sortie.trim().split(/[\r\n]+/).pop();
    console.log(`${x.code ? 'ÉCHEC ' : 'Réussi'}  ${x.nom} · ${total}`);
  }
  process.exit(r.some((x) => x.code) ? 1 : 0);
}
