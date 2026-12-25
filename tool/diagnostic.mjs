#!/usr/bin/env node
// Retrouve un appel par sa référence (« Copier la référence » dans l'application)
// et indique où regarder. Le journal ne contient aucune donnée personnelle.
//   node tool/diagnostic.mjs UT-XXXXXXXX journal.jsonl
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';

const [reference, journal] = process.argv.slice(2);
if (!/^UT-[A-Z2-9]{8}$/.test(reference ?? '') || !journal) {
  console.error('Usage : node tool/diagnostic.mjs UT-XXXXXXXX journal.jsonl');
  process.exit(2);
}
const racine = fileURLToPath(new URL('..', import.meta.url));
const contrats = JSON.parse(readFileSync(join(racine, 'test/donnees/contrats.json'), 'utf8'));
const lignes = readFileSync(journal, 'utf8').split('\n').flatMap((l) => { try { const x = JSON.parse(l); return [x.jsonPayload ?? x]; } catch { return []; } })
  .filter((l) => l.reference === reference);
if (!lignes.length) { console.error('Référence absente de ce journal.'); process.exit(1); }
const cites = (dossier, ext, texte) => readdirSync(join(racine, dossier), { recursive: true }).map(String)
  .filter((f) => ext.test(f) && !f.includes('node_modules') && readFileSync(join(racine, dossier, f), 'utf8').includes(texte)).map((f) => `${dossier}/${f}`);
for (const l of lignes) {
  console.log(`${l.nature === 'incident' ? 'INCIDENT' : 'Appel'} ${l.action} : ${l.code} (${l.dureeMs} ms, essai ${l.tentative}, serveur ${l.version})`);
  console.log(`  Module   ${l.module}`);
  console.log(`  Source   ${contrats[l.action]?.fichier ?? 'inconnue'}`);
  if (l.pile?.length) console.log(`  Pile     ${l.pile.join('\n           ')}`);
  console.log(`  Écrans   ${cites('lib', /\.dart$/, `'${l.action}'`).join(', ') || '–'}`);
  console.log(`  Tests    ${[...cites('firebase_tests', /\.test\.mjs$/, `'${l.action}'`), ...cites('test', /\.dart$/, `'${l.action}'`)].join(', ') || '–'}`);
}
