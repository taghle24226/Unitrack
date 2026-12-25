// Ajoute aux dossiers existants les clés de recherche que le serveur écrit
// désormais avec chaque nouveau dossier. Réversible : --retirer les enlève.
//
//   npm --prefix functions run build
//   node scripts/recherche.mjs --projet P [--institution ID] [--appliquer] [--retirer]
//
// Par défaut, simulation : rien n'est écrit. Sur un projet réel, l'écriture
// demande en plus --confirmer P. Seul le champ « recherche » est touché.
import { applicationDefault, deleteApp, initializeApp } from 'firebase-admin/app';
import { FieldPath, FieldValue, getFirestore } from 'firebase-admin/firestore';
import { pathToFileURL } from 'node:url';
import recherche from '../lib/noyau/recherche.js';

export async function completer(db, { institution, appliquer = false, retirer = false } = {}) {
  const bilan = {};
  const etabs = institution ? [db.doc(`institutions/${institution}`)] : (await db.collection('institutions').listDocuments());
  for (const e of etabs) {
    for (const c of recherche.COLLECTIONS_CHERCHABLES) {
      let suite = null;
      for (;;) {
        let q = e.collection(c).orderBy(FieldPath.documentId()).limit(300);
        if (suite) q = q.startAfter(suite);
        const page = await q.get();
        const lot = db.batch();
        let n = 0;
        for (const d of page.docs) {
          const avant = d.get('recherche');
          const apres = retirer ? undefined : recherche.indexer(c, d.data()).recherche;
          if (JSON.stringify(avant) === JSON.stringify(apres)) continue;
          // Un dossier changé entre-temps par l'application fait échouer le lot.
          lot.update(d.ref, { recherche: apres ?? FieldValue.delete() }, { lastUpdateTime: d.updateTime });
          n++;
        }
        bilan[c] = { lus: (bilan[c]?.lus ?? 0) + page.size, changes: (bilan[c]?.changes ?? 0) + n };
        if (appliquer && n) await lot.commit();
        if (page.size < 300) break;
        suite = page.docs[page.size - 1].id;
      }
    }
  }
  return bilan;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const args = process.argv.slice(2);
  const lire = (n) => { const i = args.indexOf(`--${n}`); return i < 0 ? undefined : args[i + 1]; };
  const projet = lire('projet'), appliquer = args.includes('--appliquer');
  if (!projet) { console.error('Usage : --projet P [--institution ID] [--appliquer] [--retirer] [--confirmer P]'); process.exit(2); }
  const emulateur = !!process.env.FIRESTORE_EMULATOR_HOST;
  if (appliquer && !emulateur && lire('confirmer') !== projet) { console.error(`Projet réel : ajoutez --confirmer ${projet}.`); process.exit(1); }
  const app = initializeApp(emulateur ? { projectId: projet } : { projectId: projet, credential: applicationDefault() });
  console.table(await completer(getFirestore(app), { institution: lire('institution'), appliquer, retirer: args.includes('--retirer') }));
  if (!appliquer) console.log('Simulation : rien n\'a été écrit.');
  await deleteApp(app);
}
