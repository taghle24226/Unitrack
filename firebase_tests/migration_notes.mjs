// Copie les anciennes notes `notes/{matiere}_{etudiant}` vers le format daté
// `notes/{matiere}_{etudiant}_{année}`, sur les émulateurs LOCAUX uniquement.
//
//   node migration_notes.mjs simuler                  montre le plan, n'écrit rien
//   node migration_notes.mjs appliquer                sauvegarde puis copie
//   node migration_notes.mjs annuler <sauvegarde>     retire les seules copies
//
// L'application n'a pas besoin de cette migration : elle lit les deux formats
// et date chaque note à sa prochaine saisie. Voir docs/MIGRATION.md.
import { writeFileSync, readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

/** Septembre à août, comme Semestre.anneeUniversitaire dans l'application. */
export function anneeUniversitaire(date) {
  const debut = date.getMonth() >= 8 ? date.getFullYear() : date.getFullYear() - 1;
  return `${debut}-${debut + 1}`;
}

/**
 * Décide du sort de chaque ancienne note, avec les mêmes critères que
 * lib/services/periode_notes.dart. Une note ambiguë n'est jamais datée.
 */
export function planifier({ notes, resultats, matieres, anneeDe = anneeUniversitaire }) {
  const plan = { copier: [], dejaFaites: [], ambigues: [], ignorees: [] };
  const datees = new Set(notes.filter((n) => n.anneeUniv).map((n) => `${n.matiereId}_${n.etudiantId}_${n.anneeUniv}`));
  const idsParNom = new Map();
  for (const m of matieres) idsParNom.set(m.nom, [...(idsParNom.get(m.nom) ?? []), m.id]);
  const publiees = new Map(); // « matière_étudiant » → années déjà publiées
  for (const r of resultats) {
    for (const l of r.lignes ?? []) {
      for (const id of l.matiereId ? [l.matiereId] : idsParNom.get(l.matiere) ?? []) {
        const cle = `${id}_${r.etudiantId}`;
        publiees.set(cle, (publiees.get(cle) ?? new Set()).add(r.anneeUniv));
      }
    }
  }
  for (const n of notes) {
    if (n.anneeUniv) continue;
    if (n.td == null && n.tp == null && n.examen == null) {
      plan.ignorees.push({ id: n.id, motif: 'note vide' });
    } else if (!(n.updatedAt instanceof Date)) {
      plan.ambigues.push({ id: n.id, motif: 'date de modification absente' });
    } else {
      const annee = anneeDe(n.updatedAt);
      const autres = [...(publiees.get(`${n.matiereId}_${n.etudiantId}`) ?? [])].filter((a) => a !== annee);
      const cible = `${n.matiereId}_${n.etudiantId}_${annee}`;
      if (datees.has(cible)) plan.dejaFaites.push({ id: n.id, cible });
      else if (autres.length) plan.ambigues.push({ id: n.id, motif: `matière déjà publiée en ${autres.join(', ')}` });
      else plan.copier.push({ id: n.id, cible, annee });
    }
  }
  return plan;
}

// ─── Accès aux émulateurs ───────────────────────────────────────────────────

const PROJET = process.env.PROJET ?? 'unitrack-2026';
const HOTE = process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080';
const RACINE = `projects/${PROJET}/databases/(default)/documents`;
const API = `http://${HOTE}/v1`;
const entetes = { 'Content-Type': 'application/json', Authorization: 'Bearer owner' };

function verifierHote() {
  const nom = HOTE.split(':')[0];
  if (!['127.0.0.1', 'localhost'].includes(nom)) {
    throw new Error(`Hôte refusé : ${HOTE}. Ce script ne parle qu'aux émulateurs locaux.`);
  }
}

const appel = async (methode, chemin, corps) => {
  const r = await fetch(`${API}/${chemin}`, { method: methode, headers: entetes, body: corps && JSON.stringify(corps) });
  if (!r.ok) throw new Error(`${methode} ${chemin} : ${r.status} ${await r.text()}`);
  return r.json();
};

const valeur = (v) => {
  if ('integerValue' in v) return Number(v.integerValue);
  if ('timestampValue' in v) return new Date(v.timestampValue);
  if ('arrayValue' in v) return (v.arrayValue.values ?? []).map(valeur);
  if ('mapValue' in v) return objet(v.mapValue.fields);
  if ('nullValue' in v) return null;
  return Object.values(v)[0];
};
const objet = (champs = {}) => Object.fromEntries(Object.entries(champs).map(([k, v]) => [k, valeur(v)]));

async function lire(collection) {
  const docs = [];
  for (let page = ''; ;) {
    const r = await appel('GET', `${RACINE}/${collection}?pageSize=300${page && `&pageToken=${page}`}`);
    docs.push(...(r.documents ?? []));
    if (!(page = r.nextPageToken)) return docs;
  }
}
const lisible = (d) => ({ ...objet(d.fields), id: d.name.split('/').pop() });

export async function executer(action, fichier, journal = console.log) {
  verifierHote();
  if (action === 'annuler') {
    const { copies } = JSON.parse(readFileSync(fichier, 'utf8'));
    let retirees = 0;
    for (const { cible, updateTime } of copies) {
      try {
        // Une copie modifiée depuis contient une vraie saisie : on la garde.
        await appel('POST', `${RACINE}:commit`, {
          writes: [{ delete: `${RACINE}/notes/${cible}`, currentDocument: { updateTime } }],
        });
        retirees++;
      } catch (e) {
        if (!/FAILED_PRECONDITION|NOT_FOUND/.test(e.message)) throw e;
        journal(`Conservée, modifiée depuis la copie : ${cible}`);
      }
    }
    journal(`${retirees} copie(s) retirée(s) sur ${copies.length}. Les notes d'origine n'ont jamais été modifiées.`);
    return { retirees };
  }
  const [notes, resultats, matieres] = await Promise.all(['notes', 'resultats', 'matieres'].map(lire));
  const plan = planifier({
    notes: notes.map(lisible), resultats: resultats.map(lisible), matieres: matieres.map(lisible),
  });
  for (const [titre, liste] of Object.entries(plan)) {
    journal(`${titre} : ${liste.length}`);
    for (const l of liste) journal(`  ${l.id}${l.cible ? ` → ${l.cible}` : ''}${l.motif ? ` (${l.motif})` : ''}`);
  }
  if (action !== 'appliquer') {
    journal('Simulation : rien n’a été écrit.');
    return { plan };
  }
  // La sauvegarde est écrite avant la première copie, puis complétée.
  const sauvegarde = fichier ?? `sauvegarde-notes-${new Date().toISOString().replace(/[:.]/g, '-')}.json`;
  const contenu = { projet: PROJET, date: new Date().toISOString(), notes, copies: [] };
  const ecrire = () => writeFileSync(sauvegarde, JSON.stringify(contenu, null, 1));
  ecrire();
  const parId = new Map(notes.map((d) => [d.name.split('/').pop(), d]));
  for (const { id, cible, annee } of plan.copier) {
    const cree = await appel('POST', `${RACINE}/notes?documentId=${cible}`, {
      fields: { ...parId.get(id).fields, anneeUniv: { stringValue: annee } },
    });
    contenu.copies.push({ id, cible, updateTime: cree.updateTime });
    ecrire();
  }
  journal(`${plan.copier.length} copie(s). Sauvegarde : ${sauvegarde}`);
  return { plan, sauvegarde };
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [action = 'simuler', fichier] = process.argv.slice(2);
  if (!['simuler', 'appliquer', 'annuler'].includes(action) || (action === 'annuler' && !fichier)) {
    console.error('Usage : node migration_notes.mjs simuler | appliquer | annuler <sauvegarde.json>');
    process.exit(1);
  }
  await executer(action, fichier);
}
