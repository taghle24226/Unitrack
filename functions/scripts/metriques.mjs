// Latence p50/p95, taux d'erreurs et lectures par action, depuis le journal
// structuré (une ligne JSON par appel) :
//   node functions/scripts/metriques.mjs journal.jsonl
// En production, exporter les lignes de la fonction « api » du journal Google.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const centile = (l, p) => l[Math.min(l.length - 1, Math.ceil(p * l.length) - 1)];
export function resumer(texte) {
  const par = new Map();
  for (const brut of texte.split('\n')) {
    let l; try { l = JSON.parse(brut); } catch { continue; }
    l = l.jsonPayload ?? l;
    if (!l.action || typeof l.dureeMs !== 'number') continue;
    const cle = `${l.module}/${l.action}`;
    par.set(cle, [...(par.get(cle) ?? []), l]);
  }
  return [...par].map(([action, l]) => {
    const d = l.map((x) => x.dureeMs).sort((a, b) => a - b), r = l.map((x) => x.lectures ?? 0).sort((a, b) => a - b);
    const nb = (f) => l.filter(f).length;
    return {
      action, appels: l.length, p50: centile(d, 0.5), p95: centile(d, 0.95), incidents: nb((x) => x.nature === 'incident'),
      refus: nb((x) => x.nature !== 'incident' && x.code !== 'ok'), tauxIncident: +(100 * nb((x) => x.nature === 'incident') / l.length).toFixed(1), lecturesP50: centile(r, 0.5), lecturesMax: r.at(-1),
    };
  }).sort((a, b) => b.p95 - a.p95);
}
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) console.table(resumer(readFileSync(process.argv[2] ?? 0, 'utf8')));
