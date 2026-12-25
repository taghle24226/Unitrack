// Diffusion à grande échelle, reprise après une panne et entretien quotidien.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { banc } from './banc.mjs';

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= '127.0.0.1:9199';
process.env.GCLOUD_PROJECT ??= 'demo-unitrack';
process.env.FUNCTIONS_EMULATOR = 'true';
await import('../functions/lib/index.js');
const file = (await import('../functions/lib/noyau/file.js')).default;
const { compter, lectures } = (await import('../functions/lib/noyau/incident.js')).default;
const { db, seau } = (await import('../functions/lib/noyau/index.js')).default;
const { quotidien } = (await import('../functions/lib/recrutement/index.js')).default;

const ABONNES = 1050, MEMBRES = 20, R = 'reseau/v1';
// Plus tard : le déclencheur, à l'heure réelle, laisse le test mener la file.
const T0 = new Date(Date.now() + 12 * 3_600_000), plus = (s) => new Date(T0.getTime() + s * 1000), jours = (n) => plus(n * 86_400);
const col = (c) => db.collection(`${R}/${c}`);
const uid = (i) => `ens${String(i).padStart(4, '0')}`;
let b;
const semer = async (n, faire) => { for (let i = 0; i < n; i += 400) { const l = db.batch(); for (let k = i; k < Math.min(n, i + 400); k++) faire(l, k); await l.commit(); } };
const vider = async (t) => { for (let i = 0; i < 200; i++) if (!Object.keys(await file.balayer(t)).length) return; throw new Error('file sans fin'); };
const compte = async (q) => (await q.count().get()).data().count;
const offre = (o) => ({ disciplines: ['info.reseaux'], matiere: 'Routage', etablissement: 'Université B', institutionId: 'b', modalite: 'presentiel', ville: '', type: 'reguliere', statut: 'publiee', version: 1, versionAlerte: 1, limite: jours(20), recruteurs: [], ...o });

before(async () => {
  b = await banc({ storage: true });
  await b.etablissement('b', { recrutement: { actif: true } });
  const profil = (alertes, cles, mode = 'immediat') => ({ alertes, cles, mode, verifie: true, exclus: [], bloques: [], villes: [], modalites: [] });
  await semer(ABONNES, (l, i) => l.set(col('profils').doc(uid(i)), profil(true, ['info.reseaux', 'info'])));
  // Chaque membre déclenche une fonction : seuls ceux du dernier essai existent.
  await semer(MEMBRES, (l, i) => l.set(db.doc(`institutions/b/members/${uid(i)}`), { uid: uid(i), statut: 'actif', roles: ['enseignant'], droits: [] }));
  await semer(120, (l, i) => { l.set(col('profils').doc(`autre${i}`), profil(true, ['gestion.compta'])); l.set(col('profils').doc(`muet${i}`), profil(false, ['info.reseaux'])); });
  // Un appareil sur cinq personnes, dont dix jetons périmés.
  await semer(210, (l, i) => l.set(col('appareils').doc(`t${i}`), { uid: uid(i * 5), jeton: `${i < 10 ? 'invalide' : 'ok'}-${i}`, langue: 'fr', plateforme: 'android' }));
});
after(() => b.fermer());

test(`${ABONNES} abonnés : panne au milieu, reprise, ni oubli ni doublon`, { timeout: 120_000 }, async () => {
  await col('offres').doc('o1').set(offre());
  const lot = db.batch();
  file.deposer(lot, 'reseau.offre', 'o1:1', { id: 'o1', version: 1 }, T0);
  await lot.commit();
  const ref = (await db.collection('file_attente').where('type', '==', 'reseau.offre').get()).docs[0].ref;
  const vraie = db.getAll.bind(db);
  let pages = 0;
  db.getAll = (...x) => (x.length > 1 && ++pages === 3 ? Promise.reject(Object.assign(new Error('coupure'), { code: 14 })) : vraie(...x));
  const t = Date.now();
  await compter(async () => {
    assert.equal(await file.traiter(ref, T0), 'attente');
    assert.equal(await compte(db.collectionGroup('notifications')), 400, 'deux pages rangées avant la panne');
    db.getAll = vraie;
    assert.equal(await file.traiter(ref, plus(120)), 'fait');
    const s = (Date.now() - t) / 1000;
    console.log(`  ${ABONNES} avis en ${s.toFixed(1)} s, ${Math.round(ABONNES / s)} par seconde, ${lectures()} lectures.`);
    // Une lecture du profil et une de la boîte par abonné, plus la page rejouée.
    assert.ok(lectures() >= ABONNES * 2 && lectures() < ABONNES * 2 + 450, `${lectures()} lectures`);
  });
  assert.equal(await compte(db.collectionGroup('notifications').where('type', '==', 'offre')), ABONNES);
  await vider(plus(130));
  assert.equal(await compte(col('envois_simules')), 210);
  assert.equal(await compte(col('appareils')), 200, 'jetons périmés retirés');
  // Le même événement rejoué n'ajoute rien.
  await ref.update({ statut: 'attente', suite: null, bailLe: null });
  await file.traiter(ref, plus(200));
  await vider(plus(210));
  assert.equal(await compte(db.collectionGroup('notifications')), ABONNES);
  assert.equal(await compte(col('envois_simules')), 210);
});

test('offre retirée pendant la diffusion : les pages suivantes ne partent pas', async () => {
  await col('offres').doc('o2').set(offre());
  const lot = db.batch();
  file.deposer(lot, 'reseau.offre', 'o2:1', { id: 'o2', version: 1 }, T0);
  await lot.commit();
  const ref = (await db.collection('file_attente').where('donnees.id', '==', 'o2').get()).docs[0].ref;
  const vraie = db.getAll.bind(db);
  let pages = 0;
  db.getAll = async (...x) => { if (x.length > 1 && ++pages === 2) await col('offres').doc('o2').update({ statut: 'annulee' }); return vraie(...x); };
  assert.equal(await file.traiter(ref, T0), 'fait');
  db.getAll = vraie;
  assert.equal(await compte(db.collectionGroup('notifications').where('lien.id', '==', 'o2')), 400);
});

test('chaque jour : expirations, accès datés, résumé, avis anciens et CV', { timeout: 120_000 }, async () => {
  await semer(ABONNES - MEMBRES, (l, i) => l.delete(col('profils').doc(uid(i + MEMBRES))));
  await col('disponibilites').doc('d1').set({ uid: uid(1), statut: 'publiee', version: 1, expireLe: T0, exclus: [], institutions: [], cible: 'tous' });
  await col('disponibilites').doc('d2').set({ uid: uid(2), statut: 'publiee', version: 1, expireLe: jours(2), exclus: [], institutions: [], cible: 'tous' });
  await col('offres').doc('o3').set(offre({ limite: T0 }));
  await col('profils').doc(uid(4)).update({ mode: 'resume' });
  await db.doc(`institutions/b/members/${uid(3)}`).update({ accesAu: T0 });
  await col('fils').doc('f1').set({ institutionId: 'b', recruteurs: ['ancien'], statut: 'ouvert', messages: 0, titre: '' });
  await db.doc('institutions/b/members/ancien').set({ uid: 'ancien', statut: 'actif', roles: ['recruteur'], droits: [], accesAu: T0 });
  const pdf = Buffer.from('%PDF-1.4\n%%EOF');
  await seau().file('reseau/cv/x/vieux.pdf').save(pdf, { resumable: false });
  await seau().file('reseau/cv/x/garde.pdf').save(pdf, { resumable: false });
  await seau().file('reseau/cv/x/orphelin.pdf').save(pdf, { resumable: false });
  await col('cvs').doc('vieux').set({ uid: 'x', chemin: 'reseau/cv/x/vieux.pdf', statut: 'sain', expireLe: T0 });
  await col('cvs').doc('garde').set({ uid: 'x', chemin: 'reseau/cv/x/garde.pdf', statut: 'sain', expireLe: jours(300) });
  await col('partages').doc('p1').set({ cvId: 'vieux', filId: 'f1', statut: 'actif', expireLe: jours(5) });
  const t = plus(3600);
  await quotidien(t);
  await quotidien(t); // Deux déclenchements le même jour : un seul traitement.
  await vider(t);
  const s = async (c, id, champ) => (await col(c).doc(id).get()).get(champ);
  assert.deepEqual([await s('disponibilites', 'd1', 'statut'), await s('disponibilites', 'd2', 'statut'), await s('offres', 'o3', 'statut')], ['expiree', 'publiee', 'expiree']);
  assert.deepEqual([await s('profils', uid(3), 'verifie'), await s('profils', uid(5), 'verifie')], [false, true]);
  assert.deepEqual(await s('fils', 'f1', 'recruteurs'), []);
  const avis = async (u, type) => (await db.collection(`${R}/boites/${u}/notifications`).where('type', '==', type).get()).size;
  assert.deepEqual([await avis(uid(1), 'expiration'), await avis(uid(2), 'expiration'), await avis(uid(3), 'affiliation'), await avis(uid(4), 'resume'), await avis(uid(5), 'resume')], [1, 1, 1, 1, 0]);
  assert.equal(await s('partages', 'p1', 'statut'), 'revoque');
  const existe = async (n) => (await seau().file(`reseau/cv/x/${n}.pdf`).exists())[0];
  assert.deepEqual([await existe('vieux'), await existe('garde')], [false, true]);
  assert.equal(await existe('orphelin'), true, 'un dépôt récent n\'est pas pris pour un orphelin');
  await quotidien(jours(70));
  await vider(jours(70));
  assert.equal(await existe('orphelin'), false);
  assert.equal(await compte(db.collectionGroup('notifications').where('creeLe', '<', jours(1))), 0, 'avis de plus de soixante jours effacés');
  assert.equal(await compte(db.collection('file_attente').where('statut', '==', 'echec')), 0);
});
