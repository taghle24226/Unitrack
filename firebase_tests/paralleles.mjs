// Lance les suites sur plusieurs jeux d'émulateurs à la fois, chacun avec ses
// ports, sa base et ses fonctions : les résultats ne dépendent pas les uns des
// autres.   npm test            toutes les suites
//           npm test pedagogie  celles dont le nom contient « pedagogie »
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const racine = fileURLToPath(new URL('..', import.meta.url));
const ici = `${racine}firebase_tests`;
const LOTS = [
  ['regles', 'migration', 'plateforme'],
  ['migration_institution', 'listes', 'pedagogie', 'technique', 'recrutement_charge'],
  ['recrutement'],
];
const filtres = process.argv.slice(2);
const lots = LOTS.map((l) => l.filter((s) => !filtres.length || filtres.some((f) => s.includes(f)))).filter((l) => l.length);
if (!lots.length) { console.error('Aucune suite de ce nom.'); process.exit(2); }
const config = JSON.parse(readFileSync(`${racine}firebase.json`, 'utf8'));

const lancer = (suites, i) => new Promise((fin) => {
  const port = (p) => p + i * 20;
  const fichier = `${racine}firebase.lot${i}.json`;
  const emulators = Object.fromEntries(Object.entries(config.emulators).map(([k, v]) => [k, v.port ? { ...v, port: port(v.port) } : v]));
  Object.assign(emulators, { hub: { port: 4400 + i * 20 }, logging: { port: 4500 + i * 20 }, eventarc: { port: 9299 + i * 20 }, tasks: { port: 9499 + i * 20 } });
  emulators.firestore.websocketPort = 9150 + i * 20;
  writeFileSync(fichier, JSON.stringify({ ...config, emulators }));
  const journal = `${racine}firebase_tests/journal${i}.jsonl`;
  rmSync(journal, { force: true });
  // Storage garde ses fichiers dans TMPDIR et l'efface en s'arrêtant : partagé,
  // le premier jeu terminé ferait tomber l'autre.
  const dossier = mkdtempSync(join(tmpdir(), 'unitrack-'));
  let sortie = '';
  const p = spawn(`${ici}/node_modules/.bin/firebase`, ['emulators:exec', '--project', 'demo-unitrack', '--config', fichier, '--only', 'auth,firestore,storage,functions',
    `cd '${ici}' && node --test --test-concurrency=1 ${suites.map((s) => `${s}.test.mjs`).join(' ')}`], {
    cwd: dossier, env: { ...process.env, TMPDIR: dossier, UNITRACK_JOURNAL: journal, UNITRACK_FONCTIONS: `127.0.0.1:${port(5001)}` },
  });
  for (const flux of [p.stdout, p.stderr]) flux.on('data', (d) => { sortie += d; if (process.env.DIRECT) process.stdout.write(`${i}| ${d}`); });
  p.on('close', (code) => {
    rmSync(fichier, { force: true });
    rmSync(dossier, { recursive: true, force: true });
    console.log(`\n──── ${suites.join(', ')} : ${code === 0 ? 'réussi' : 'ÉCHEC'} ────\n${sortie}`);
    const nombre = (cle) => Number(sortie.match(new RegExp(`^(?:ℹ|#) ${cle} (\\d+)`, 'm'))?.[1] ?? 0);
    fin({ code, pass: nombre('pass'), fail: nombre('fail'), skipped: nombre('skipped') });
  });
});
const r = await Promise.all(lots.map(lancer));
const somme = (k) => r.reduce((s, x) => s + x[k], 0);
console.log(`Total : ${somme('pass')} réussis, ${somme('fail')} échoués, ${somme('skipped')} ignorés.`);
process.exit(r.some((x) => x.code !== 0) ? 1 : 0);
