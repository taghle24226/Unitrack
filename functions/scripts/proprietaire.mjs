// Donne à UN compte existant l'accès propriétaire de la plateforme.
//
//   node scripts/proprietaire.mjs --projet unitrack-2026 --uid <UID>
//
// Par défaut, simulation : rien n'est écrit. L'écriture demande --appliquer,
// et sur un projet réel --confirmer "<projet>/<uid>" en toutes lettres.
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';

const args = process.argv.slice(2);
const lire = (n) => { const i = args.indexOf(`--${n}`); return i < 0 ? undefined : args[i + 1]; };
const projet = lire('projet'), uid = lire('uid'), appliquer = args.includes('--appliquer');
if (!projet || !uid) {
  console.error('Usage : --projet <projet> --uid <uid> [--appliquer] [--confirmer "<projet>/<uid>"]');
  process.exit(2);
}
const emulateur = !!process.env.FIRESTORE_EMULATOR_HOST && !!process.env.FIREBASE_AUTH_EMULATOR_HOST;
initializeApp(emulateur ? { projectId: projet } : { projectId: projet, credential: applicationDefault() });
const compte = await getAuth().getUser(uid).catch(() => null);
if (!compte) { console.error(`Aucun compte ${uid} dans ${projet}.`); process.exit(1); }
const facteurs = compte.multiFactor?.enrolledFactors?.length ?? 0;
console.log(`Projet : ${projet}${emulateur ? ' (émulateurs)' : ' (RÉEL)'}\nCompte : ${compte.email}\nEmail vérifié : ${compte.emailVerified ? 'oui' : 'NON'}\nSeconds facteurs : ${facteurs}`);
if (!compte.emailVerified) { console.error('Refusé : l\'adresse email doit être vérifiée.'); process.exit(1); }
if (!facteurs) console.log('La console restera fermée tant qu\'un second facteur n\'est pas enregistré.');
const db = getFirestore();
const equipe = db.collection('plateforme/v1/equipe');
const deja = (await equipe.where('permissions', 'array-contains', 'proprietaire').get()).docs.map((d) => d.id);
if (deja.length && !deja.includes(uid)) { console.error(`Refusé : un propriétaire existe déjà (${deja.join(', ')}).`); process.exit(1); }
if (!appliquer) { console.log('Simulation : rien n\'a été écrit. Ajoutez --appliquer pour écrire.'); process.exit(0); }
if (!emulateur && lire('confirmer') !== `${projet}/${uid}`) { console.error(`Projet réel : ajoutez --confirmer "${projet}/${uid}".`); process.exit(1); }
const lot = db.batch();
lot.set(equipe.doc(uid), { email: compte.email, nom: compte.displayName ?? 'Propriétaire', permissions: ['proprietaire'], actif: true, majLe: FieldValue.serverTimestamp() });
lot.create(db.collection('plateforme/v1/journal').doc(), { action: 'proprietaire.initialisation', cible: uid, detail: {}, institutionId: '', uid: 'commande', email: compte.email, le: FieldValue.serverTimestamp() });
await lot.commit();
console.log('Accès propriétaire enregistré.');
process.exit(0);
