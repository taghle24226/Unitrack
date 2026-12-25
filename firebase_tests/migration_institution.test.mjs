// Ancienne base fictive → établissement pilote : simulation, sauvegarde,
// coupure, reprise, rapprochement, conflit, retour arrière et restauration.
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, describe, test } from 'node:test';
import { assertFails as refuse, assertSucceeds as accepte, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, collection, doc, getDoc, getDocs, query, setDoc, updateDoc, where } from 'firebase/firestore';

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= '127.0.0.1:9199';
const M = await import('../functions/scripts/migration.mjs');

const PROJET = 'demo-migration-institution';
const lire = (f) => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8');
const PILOTE = 'pilote', RSS = 'RSS - Réseau Système Sécurité';
const url = (chemin) => `http://${process.env.FIREBASE_STORAGE_EMULATOR_HOST}/v0/b/x/o/${encodeURIComponent(chemin)}?alt=media&token=t`;
const le = (a, m, j) => Timestamp.fromDate(new Date(Date.UTC(a, m - 1, j, 10)));
let env, ctx, base, fin, avant;
const db = (uid) => env.authenticatedContext(uid, { email: `${uid}@unitrack.test` }).firestore();
const I = `institutions/${PILOTE}`;
const anciennes = async () => JSON.stringify(Object.fromEntries(await Promise.all(Object.keys(M.ANCIENNES).map(async (c) =>
  [c, (await getDocs(collection(base, c))).docs.map((d) => [d.id, d.data()])]))));
const nombre = async (c) => (await getDocs(collection(base, `${I}/${c}`))).size;

const comptes = [
  ['etu', 'etudiant', RSS, 'L2'], ['karim', 'etudiant', RSS, 'L2'], ['perdue', 'etudiant', '', ''],
  ['prof', 'enseignant', '', ''], ['directrice', 'scolarite', '', '', true], ['ancienne', 'scolarite', '', '', undefined], ['attente', 'enseignant', '', '', false],
  ['double1', 'etudiant', RSS, 'L3', true, 'meme@unitrack.test'], ['double2', 'etudiant', RSS, 'L3', true, 'meme@unitrack.test'],
];

before(async () => {
  env = await initializeTestEnvironment({ projectId: PROJET, firestore: { rules: lire('firestore.rules') } });
  await env.clearFirestore();
  await new Promise((pret) => { env.withSecurityRulesDisabled((c) => { base = c.firestore(); pret(); return new Promise((r) => { fin = r; }); }); });
  ctx = M.ouvrir(PROJET);
  for (const [f] of [[...(await ctx.seau.getFiles())[0]]].flat().map((f) => [f])) await f.delete();
  const existants = (await ctx.auth.listUsers()).users.map((u) => u.uid);
  if (existants.length) await ctx.auth.deleteUsers(existants);
  const ecrire = [];
  const poser = (chemin, d) => ecrire.push(setDoc(doc(base, chemin), d));
  for (const [uid, role, filiere, niveau, valide, email] of comptes) {
    // « double2 » n'a pas de compte de connexion : Auth refuse deux fois un email.
    if (uid !== 'double2') await ctx.auth.createUser({ uid, email: email ?? `${uid}@unitrack.test`, emailVerified: uid === 'prof' });
    poser(`utilisateurs/${uid}`, {
      uid, prenom: uid, nom: 'Fictif', role, filiere, niveau, email: email ?? `${uid}@unitrack.test`, createdAt: le(2025, 9, 1),
      ...(valide === undefined ? {} : { compteValide: valide }),
    });
  }
  poser('utilisateurs/etu/prive/notifications', { lues: ['n1'] });
  const m = { nom: 'Algorithmique', enseignantId: 'prof', enseignantNom: 'prof Fictif', promoId: 'RSS_L2', moduleId: 'info', semestre: 'S1', credits: 6, coefficient: 3, aTP: true, statut: 'active' };
  poser('modules/info', { nom: 'Informatique', filiere: 'RSS', niveau: 'L2', semestre: 'S1', creditsTotal: 6, couleur: '#4F6EF7' });
  poser('matieres/algo', m);
  poser('config_calcul/defaut', { poidsTD: 0.3, poidsTP: 0.2, poidsExam: 0.5, seuilMatiere: 10, seuilModule: 10, seuilSemestre: 10 });
  poser('edt/RSS_L2', { filiere: 'RSS', niveau: 'L2', creneaux: [], version: 1 });
  await ctx.seau.file('cours/prof/1700000000001_tris.pdf').save(Buffer.from('%PDF-1.4 tris'), { contentType: 'application/pdf', resumable: false });
  await ctx.seau.file('rendus/etu/1700000000002_copie.pdf').save(Buffer.from('%PDF-1.4 copie'), { contentType: 'application/pdf', resumable: false });
  await ctx.seau.file('messages/etu/1700000000003_photo.png').save(Buffer.from('png'), { contentType: 'image/png', resumable: false });
  await ctx.seau.file('cours/prof/orphelin.pdf').save(Buffer.from('%PDF orphelin'), { contentType: 'application/pdf', resumable: false });
  poser('cours/c1', { matiereId: 'algo', enseignantId: 'prof', titre: 'Les tris', contenu: 'Tri', fichiers: [url('cours/prof/1700000000001_tris.pdf'), url('cours/prof/disparu.pdf')], statut: 'publie', createdAt: le(2026, 10, 1) });
  poser('cours/perdu', { matiereId: 'inconnue', enseignantId: 'prof', titre: 'x', contenu: 'x', fichiers: [], statut: 'publie' });
  poser('devoirs/tp1', { matiereId: 'algo', enseignantId: 'prof', promoId: 'RSS_L2', titre: 'TP 1', consigne: 'Trier', deadline: le(2026, 11, 1), typeNote: 'tp' });
  poser('rendus/tp1_etu', { devoirId: 'tp1', etudiantId: 'etu', enseignantId: 'prof', matiereId: 'algo', etudiantNom: 'etu Fictif', texte: 'v', fichier: url('rendus/etu/1700000000002_copie.pdf'), statut: 'corrige', note: 15.5, rendusAt: le(2026, 10, 20) });
  poser('notes/algo_etu', { etudiantId: 'etu', matiereId: 'algo', td: 14, tp: 15.5, updatedAt: le(2026, 11, 3) });
  poser('notes/algo_karim', { etudiantId: 'karim', matiereId: 'algo', td: 7, examen: 8.25, updatedAt: le(2026, 11, 3) });
  poser('notes/algo_vieux', { etudiantId: 'vieux', matiereId: 'algo', td: 3 }); // sans date
  poser('resultats/2025-2026_S1_karim', { etudiantId: 'karim', anneeUniv: '2025-2026', semestre: 'S1', moyenneGenerale: 8.4, credits: 0, publie: true, lignes: [{ matiere: 'Algorithmique', matiereId: 'algo' }] });
  // Plus d'un lot de 200 : la coupure tombe au milieu.
  for (let i = 0; i < 420; i++) poser(`absences/algo_2026${String(i).padStart(8, '0')}_etu`, { etudiantId: 'etu', matiereId: 'algo', date: le(2026, 10, 1 + (i % 28)), justifiee: i % 3 === 0 });
  poser('publications/2025-2026_S1_RSS_L2', { etat: 'finale', version: 1, versionFinale: 1, total: 1 });
  poser('publications/2025-2026_S1_RSS_L2/versions/1/resultats/karim', { moyenneGenerale: 8.4 });
  poser('salles/promo_RSS_L2', { nom: 'Promo', type: 'promo', filiere: 'RSS', niveau: 'L2', membres: [] });
  poser('salles/promo_RSS_L2/messages/m1', { auteurId: 'etu', auteurNom: 'etu Fictif', texte: null, fichier: { nom: 'photo.png', url: url('messages/etu/1700000000003_photo.png') }, envoieAt: le(2026, 10, 2) });
  poser(I, { nom: 'Université Pilote', etat: 'actif', acces: 'complet', quotas: { etudiants: 100, campus: 1 }, creeLe: le(2026, 12, 1), calendrier: { fuseau: 'Africa/Nouakchott', debutAnnee: '09-01' } });
  await Promise.all(ecrire);
  avant = await anciennes();
});
after(async () => { fin?.(); await env.cleanup(); await ctx.fermer(); });

describe('Migration vers un établissement pilote', () => {
  const dossier = mkdtempSync(join(tmpdir(), 'unitrack-migration-'));

  test('inventaire et simulation n\'écrivent rien', async () => {
    const i = await M.inventaire(ctx);
    assert.deepEqual([i.volumes.utilisateurs, i.volumes.absences, i.volumes['publications/versions/resultats'], i.fichiers], [9, 420, 1, 4]);
    const s = await M.simuler(ctx, PILOTE);
    assert.equal(s.creer, s.elements);
    assert.equal(await nombre('members'), 0);
    assert.equal(await anciennes(), avant);
    const motifs = Object.fromEntries(s.ambigus.map((a) => [a.de, a.motif]));
    assert.match(motifs['utilisateurs/ancienne'], /jamais validée/);
    assert.match(motifs['utilisateurs/perdue'], /sans promotion/);
    assert.match(motifs['utilisateurs/double1'], /partagé/);
    assert.match(motifs['utilisateurs/double2'], /aucun compte/);
    assert.match(motifs['notes/algo_vieux'], /date/);
    // Matière déjà publiée une autre année : redoublement possible.
    assert.match(motifs['notes/algo_karim'], /2025-2026/);
    assert.match(motifs['cours/perdu'], /matière inconnue/);
    assert.match(motifs['cours/c1'], /introuvable/);
    assert.match(motifs['fichier cours/prof/orphelin.pdf'], /aucun contenu/);
  });

  test('quota dépassé, établissement inconnu ou fermé : refus avant toute écriture', async () => {
    await assert.rejects(M.simuler(ctx, 'inconnu'), /inconnu/);
    await updateDoc(doc(base, I), { 'quotas.etudiants': 1 });
    await assert.rejects(M.appliquer(ctx, PILOTE, dossier), /quota/);
    await updateDoc(doc(base, I), { 'quotas.etudiants': 100, acces: 'lectureSeule' });
    await assert.rejects(M.appliquer(ctx, PILOTE, dossier), /ouvert/);
    await updateDoc(doc(base, I), { acces: 'complet' });
    assert.equal(await nombre('members'), 0);
  });

  test('coupure au milieu, puis reprise : rien en double', async () => {
    await assert.rejects(M.appliquer(ctx, PILOTE, dossier, { arreterApres: 250 }), /Interruption/);
    const partiel = await M.verifier(ctx, PILOTE);
    assert.equal(partiel.ok, false);
    await assert.rejects(M.transition(ctx, PILOTE, true), /restent ouverts/);
    const r = await M.appliquer(ctx, PILOTE, dossier);
    assert.equal(r.conflits.length, 0);
    assert.ok(r.adopter > 0, 'le lot coupé avant son suivi est reconnu');
    assert.equal(await nombre('absences'), 420);
    assert.equal(await nombre('inscriptions'), 2);
  });

  test('deuxième passage : aucune écriture, totaux exacts', async () => {
    const r = await M.appliquer(ctx, PILOTE, dossier);
    assert.deepEqual([r.creer, r.adopter, r.mettreAJour, r.ecrits, r.conflits.length], [0, 0, 0, 0, 0]);
    const v = await M.verifier(ctx, PILOTE);
    assert.deepEqual(v.ecarts, []);
    assert.deepEqual([v.lignes.notes.avant, v.lignes.notes.copies, v.lignes.notes.ambigus], [3, 1, 2]);
    assert.deepEqual([v.lignes.notes.total, v.lignes.notes.totalCopies, v.lignes.notes.totalAmbigus], [47.75, 29.5, 18.25]);
    assert.equal(await anciennes(), avant, 'les anciennes données sont intactes');
  });

  test('droits après copie : rien de supposé, rien de perdu', async () => {
    const m = async (uid) => (await getDoc(doc(base, `${I}/members/${uid}`))).data();
    assert.deepEqual([(await m('directrice')).statut, (await m('directrice')).roles], ['actif', ['scolarite']]);
    assert.equal((await m('ancienne')).statut, 'enAttente');
    assert.equal((await m('attente')).statut, 'enAttente');
    assert.equal(await m('double1'), undefined);
    assert.match((await m('etu')).matricule, /^E-\d{4}-0000\d$/);
    await accepte(getDoc(doc(db('etu'), `${I}/notes/algo_etu_2026-2027`)));
    await refuse(getDoc(doc(db('karim'), `${I}/notes/algo_etu_2026-2027`)));
    await accepte(getDocs(query(collection(db('directrice'), `${I}/notes`), where('matiereId', '==', 'algo'))));
    await refuse(getDocs(collection(db('ancienne'), `${I}/notes`)));
    await refuse(getDocs(collection(db('directrice'), `plateforme/v1/migrations/${PILOTE}/ambigus`)));
  });

  test('fichiers : même contenu, adresses dans l\'établissement', async () => {
    const c = (await getDoc(doc(base, `${I}/cours/c1`))).data();
    assert.deepEqual(c.fichiers, [`${I}/cours/prof/1700000000001_tris.pdf`]);
    assert.equal((await ctx.seau.file(c.fichiers[0]).download())[0].toString(), '%PDF-1.4 tris');
    const msg = (await getDoc(doc(base, `${I}/salles/promo_RSS_L2/messages/m1`))).data();
    assert.equal(msg.fichier.url, `${I}/messages/etu/promo_RSS_L2~1700000000003_photo.png`);
  });

  test('écriture d\'un ancien client pendant la transition : reprise ; conflit : signalé', async () => {
    await updateDoc(doc(base, 'absences/algo_202600000001_etu'), { justifiee: true });
    await updateDoc(doc(base, `${I}/rendus/tp1_etu`), { feedback: 'Saisi dans la nouvelle application' });
    await updateDoc(doc(base, 'rendus/tp1_etu'), { note: 16 });
    const r = await M.appliquer(ctx, PILOTE, dossier);
    assert.deepEqual([r.mettreAJour, r.conflits], [1, [`${I}/rendus/tp1_etu`]]);
    assert.equal((await getDoc(doc(base, `${I}/rendus/tp1_etu`))).data().note, 15.5, 'une saisie récente n\'est jamais écrasée');
    assert.equal((await M.verifier(ctx, PILOTE)).ok, false);
    await updateDoc(doc(base, 'rendus/tp1_etu'), { note: 15.5 });
    assert.equal((await M.verifier(ctx, PILOTE)).ok, true);
  });

  test('fermeture des anciens accès, puis réouverture', async () => {
    await accepte(getDoc(doc(db('etu'), 'notes/algo_etu')));
    await M.transition(ctx, PILOTE, true);
    await refuse(getDoc(doc(db('etu'), 'notes/algo_etu')));
    await refuse(getDocs(collection(db('directrice'), 'utilisateurs')));
    await accepte(getDoc(doc(db('etu'), `${I}/notes/algo_etu_2026-2027`)));
    await M.transition(ctx, PILOTE, false);
    await accepte(getDoc(doc(db('etu'), 'notes/algo_etu')));
  });

  test('retour arrière : copies retirées, saisies récentes gardées', async () => {
    const r = await M.annuler(ctx, PILOTE);
    assert.deepEqual(r.gardes, [`${I}/rendus/tp1_etu`]);
    assert.deepEqual([await nombre('absences'), await nombre('members'), await nombre('notes'), await nombre('rendus')], [0, 0, 0, 1]);
    assert.equal((await getDoc(doc(base, 'users/etu'))).exists(), false);
    // Le fichier cité par la copie gardée reste ; les autres partent.
    assert.deepEqual((await ctx.seau.getFiles({ prefix: 'institutions/' }))[0].map((f) => f.name), [`${I}/rendus/etu/1700000000002_copie.pdf`]);
    assert.equal((await getDocs(collection(base, 'absences'))).size, 420);
  });

  test('restauration depuis la sauvegarde, et sauvegarde altérée refusée', async () => {
    await ctx.db.doc('notes/algo_etu').delete();
    await ctx.db.doc('absences/algo_202600000002_etu').delete();
    await ctx.seau.file('cours/prof/1700000000001_tris.pdf').delete();
    assert.equal((await M.restaurer(ctx, dossier)).remis, 3);
    assert.deepEqual((await getDoc(doc(base, 'notes/algo_etu'))).data(), { etudiantId: 'etu', matiereId: 'algo', td: 14, tp: 15.5, updatedAt: le(2026, 11, 3) });
    writeFileSync(join(dossier, 'donnees.json'), readFileSync(join(dossier, 'donnees.json'), 'utf8').replace('15.5', '19.5'));
    await assert.rejects(M.restaurer(ctx, dossier), /altérée/);
  });

  test('aucun projet réel', () => {
    const hote = process.env.FIRESTORE_EMULATOR_HOST;
    for (const h of ['', 'firestore.googleapis.com:443']) {
      process.env.FIRESTORE_EMULATOR_HOST = h;
      assert.throws(() => M.ouvrir('unitrack-2026'), /émulateur local/);
    }
    process.env.FIRESTORE_EMULATOR_HOST = hote;
  });
});
