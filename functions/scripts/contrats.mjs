// Écrit docs/CONTRATS.md et test/donnees/contrats.json depuis le code compilé.
//   npm --prefix functions run contrats        (--verifier : échoue si périmé)
import { readFileSync, readdirSync, writeFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { ruptureContrats } from './rupture.mjs';

process.env.GCLOUD_PROJECT ??= 'demo-unitrack';
const racine = fileURLToPath(new URL('../../', import.meta.url));
const { ACTIONS, contratDe } = (await import('../lib/index.js')).default;
const fichiers = (d) => readdirSync(d).flatMap((f) => { const p = join(d, f); return statSync(p).isDirectory() ? fichiers(p) : p.endsWith('.ts') ? [p] : []; });
const sources = fichiers(join(racine, 'functions/src')).map((p) => [p.slice(racine.length), readFileSync(p, 'utf8')]);

/** Corps d'une fonction ou d'une action, accolades équilibrées. */
const corps = (s, i) => {
  let n = 0;
  for (let j = s.indexOf('{', i); j < s.length; j++) { if (s[j] === '{') n++; if (s[j] === '}' && --n === 0) return s.slice(i, j + 1); }
  return '';
};
const contrats = {};
for (const nom of Object.keys(ACTIONS).sort()) {
  const [fichier, texte] = sources.find(([, s]) => new RegExp(`'${nom.replaceAll('.', '\\.')}': \\w+[,\\s]`).test(s.slice(s.lastIndexOf('export const actions')))) ?? ['', ''];
  const variable = texte.match(new RegExp(`'${nom.replaceAll('.', '\\.')}': (\\w+)`, 'g'))?.pop()?.split(': ').pop();
  const debut = texte.search(new RegExp(`const ${variable}\\b[^=]*= `));
  // Les erreurs des fonctions appelées dans le même fichier comptent aussi.
  const vus = new Set(), erreurs = new Set();
  const chercher = (c) => {
    for (const m of c.matchAll(/refus\('([a-z-]+)'/g)) erreurs.add(m[1]);
    for (const m of c.matchAll(/\b([a-z]\w+)\(/gi)) {
      if (vus.has(m[1])) continue;
      vus.add(m[1]);
      const f = texte.search(new RegExp(`(function ${m[1]}\\(|const ${m[1]} = (async )?\\()`));
      if (f >= 0) chercher(corps(texte, f));
    }
  };
  if (debut >= 0) chercher(corps(texte, debut));
  const { acces, recente, lecture, toujours } = ACTIONS[nom];
  const c = contratDe(nom);
  contrats[nom] = {
    ...c, fichier, erreurs: [...erreurs].sort(),
    acces: typeof acces === 'string' ? acces : 'plateforme' in acces ? `équipe UniTrack : ${acces.plateforme}` : `établissement : ${[acces.etablissement].flat().join(' ou ') || 'tout membre actif'}`,
    contexte: [recente && 'connexion récente', lecture && 'ouverte en lecture seule', toujours && 'ouverte même suspendu'].filter(Boolean),
  };
}
// Une application déjà installée doit continuer : à version égale, un champ ne
// disparaît pas, ne change pas de type et ne devient pas obligatoire.
let avant = {};
try { avant = JSON.parse(readFileSync(join(racine, 'test/donnees/contrats.json'), 'utf8')); } catch { /* premier passage */ }
const ruptures = ruptureContrats(avant, contrats);
if (ruptures.length) { console.error(`Contrat rompu, augmentez sa version :\n  ${ruptures.join('\n  ')}`); process.exit(1); }

const EFFETS = { lecture: 'ne modifie rien', identique: 'même état', refusee: 'refusé', cle: 'reconnu par sa clé', nouvelle: 'nouvel élément' };
const md = `# Contrats des actions

Produit par \`npm --prefix functions run contrats\` ; ne pas modifier à la main.

Toutes passent par la fonction \`api\` : \`{ action, donnees, reference?, version? }\`.
La réponse porte \`_ref\`, l'erreur \`details.reference\`. Un champ suivi de « ? » est
facultatif. Erreurs communes à toutes : \`connexion\`, \`interdit\`, \`invalide\`,
\`lecture-seule\`, \`espace-ferme\`, \`reconnexion\`, \`version\`, \`interne\`.

| Action | v | Accès | Entrée | Second envoi | Erreurs propres | Source |
|---|---|---|---|---|---|---|
${Object.entries(contrats).map(([n, c]) => `| \`${n}\` | ${c.version} | ${[c.acces, ...c.contexte].join(' ; ')} | ${Object.entries(c.entree).map(([k, t]) => `${k} : ${t}`).join(', ') || '–'} | ${EFFETS[c.repetition]} | ${c.erreurs.join(', ') || '–'} | \`${c.fichier.replace('functions/src/', '')}\` |`).join('\n')}
`;
const json = `${JSON.stringify(contrats, null, 1)}\n`;
const sorties = [['docs/CONTRATS.md', md], ['test/donnees/contrats.json', json]];
if (process.argv.includes('--verifier')) {
  const perimes = sorties.filter(([f, t]) => { try { return readFileSync(join(racine, f), 'utf8') !== t; } catch { return true; } });
  if (perimes.length) { console.error(`Périmé : ${perimes.map(([f]) => f).join(', ')}. Lancez « npm --prefix functions run contrats ».`); process.exit(1); }
} else sorties.forEach(([f, t]) => writeFileSync(join(racine, f), t));
console.log(`${Object.keys(contrats).length} contrats.`);
process.exit(0);
