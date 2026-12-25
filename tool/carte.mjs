#!/usr/bin/env node
// Vérifie que docs/DEBUG_MAP.md dit encore vrai : fichiers, routes, providers,
// actions et codes d'erreur.   node tool/carte.mjs
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';
import { MODULES } from './module.mjs';

const racine = fileURLToPath(new URL('..', import.meta.url));
const lire = (f) => readFileSync(join(racine, f), 'utf8');
const dart = (d) => readdirSync(join(racine, d), { recursive: true }).map(String).filter((f) => f.endsWith('.dart')).map((f) => lire(join(d, f))).join('\n');

const carte = lire('docs/DEBUG_MAP.md').replace(/```[\s\S]*?```/g, '');
const app = dart('lib'), contrats = JSON.parse(lire('test/donnees/contrats.json')), refus = lire('lib/services/refus_backend.dart');
const routes = lire('lib/core/constants/app_routes.dart'), index = lire('firestore.indexes.json');
const fautes = [], vus = { fichiers: 0, routes: 0, providers: 0, actions: 0, codes: 0, index: 0, modules: 0 };
const verifier = (quoi, x, vrai) => { vus[quoi]++; if (!vrai) fautes.push(`${quoi} : ${x}`); };

for (const [, x] of carte.matchAll(/`([^`]+)`/g)) {
  if (/^(node|python3) /.test(x)) {
    const [, fichier, module] = x.split(' ');
    verifier('fichiers', fichier, existsSync(join(racine, fichier)));
    if (fichier === 'tool/module.mjs') verifier('modules', module, module in MODULES);
  } else if (/^[\w./-]+\.(dart|ts|mjs|json|rules|py)$/.test(x)) verifier('fichiers', x, existsSync(join(racine, x)));
  else if (/Provider$/.test(x)) verifier('providers', x, new RegExp(`final ${x}\\b`).test(app));
}
for (const [ligne] of carte.matchAll(/^- .*$/gm)) {
  const apres = (mot) => ligne.match(new RegExp(`${mot}s? ((?:[^·;]|\`[^\`]*\`)*)`))?.[1].match(/`[^`]+`/g)?.map((s) => s.slice(1, -1)) ?? [];
  for (const r of apres('[Rr]oute')) {
    if (r.startsWith('?')) continue;
    // « /fils/:id » est une page rangée sous une route déclarée.
    const base = r.replace(/\/(fils\/:id|cv)$/, '');
    verifier('routes', r, routes.includes(`'${r}'`) || (base !== r && routes.includes(`'${base}'`)));
  }
  for (const a of apres('[Aa]ction')) verifier('actions', a, a in contrats);
  for (const i of apres('index')) verifier('index', i, index.includes(`"collectionGroup": "${i}"`));
}
const codes = carte.slice(carte.indexOf('## 4.'), carte.indexOf('## 5.'));
for (const [, c] of codes.matchAll(/^\| `([a-z-]+)` \|/gm)) verifier('codes', c, refus.includes(`'${c}'`));

if (fautes.length) { console.error(`Carte à corriger :\n  ${fautes.join('\n  ')}`); process.exit(1); }
console.log(`Carte exacte : ${Object.entries(vus).map(([k, n]) => `${n} ${k}`).join(', ')}.`);
