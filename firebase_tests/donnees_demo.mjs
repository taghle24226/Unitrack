// Remplit les émulateurs LOCAUX avec une promotion fictive.
// Ce script n'écrit que sur 127.0.0.1 : il ne peut pas toucher la production.
// Mot de passe de tous les comptes : demo1234
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, doc, setDoc } from 'firebase/firestore';
import { readFileSync } from 'node:fs';
import { pdf } from './pdf_demo.mjs';

const PROJET = 'unitrack-2026'; // identifiant attendu par l'application
const AUTH = 'http://127.0.0.1:9099';
const STORAGE = 'http://127.0.0.1:9199/v0/b/unitrack-2026.firebasestorage.app/o';
const RSS = 'RSS - Réseau Système Sécurité';

const comptes = [
  ['etudiant', 'Sara', 'Benali', 'etudiant', RSS, 'L2'],
  ['karim', 'Karim', 'Cherif', 'etudiant', RSS, 'L2'],
  ['lina', 'Lina', 'Djebbar', 'etudiant', RSS, 'L2'],
  ['youcef', 'Youcef', 'Hamdi', 'etudiant', RSS, 'L2'],
  ['rima', 'Rima', 'Mansouri', 'etudiant', 'DSI - Développement Système Informatique', 'L1'],
  ['nour', 'Nour', 'Saadi', 'etudiant', RSS, 'L3'],
  ['enseignant', 'Nadia', 'Morel', 'enseignant', '', ''],
  ['enseignant2', 'Paul', 'Girard', 'enseignant', '', ''],
  ['scolarite', 'Claire', 'Dubois', 'scolarite', '', ''],
  ['attente', 'Omar', 'Lefevre', 'enseignant', '', '', false],
];

const entetes = { 'Content-Type': 'application/json', Authorization: 'Bearer owner' };
await fetch(`${AUTH}/emulator/v1/projects/${PROJET}/accounts`, { method: 'DELETE', headers: entetes });
for (const [uid] of comptes) {
  const r = await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/projects/${PROJET}/accounts`, {
    method: 'POST', headers: entetes,
    body: JSON.stringify({ localId: uid, email: `${uid}@unitrack.test`, password: 'demo1234' }),
  });
  if (!r.ok) throw new Error(`Compte ${uid} : ${await r.text()}`);
}

// Documents de cours : un texte de quatre pages et un document scanné.
async function deposer(nom, octets) {
  const r = await fetch(`${STORAGE}?name=${encodeURIComponent(nom)}`, {
    method: 'POST', headers: { 'Content-Type': 'application/pdf', Authorization: 'Bearer owner' }, body: octets,
  });
  if (!r.ok) throw new Error(`Fichier ${nom} : ${await r.text()}`);
  const { downloadTokens } = await r.json();
  return `${STORAGE}/${encodeURIComponent(nom)}?alt=media&token=${downloadTokens}`;
}
const corpus = JSON.parse(readFileSync(new URL('../test/donnees/corpus_ia.json', import.meta.url)));
const supportTris = await deposer('cours/enseignant/1700000000001_complexite-et-tris.pdf',
  pdf(corpus.documents.find((d) => d.id === 'algo-tris').pages));
const supportScanne = await deposer('cours/enseignant/1700000000002_notes-scannees.pdf', pdf(['', '']));

const maintenant = new Date();
const ts = (jours, h = 10, m = 0) => Timestamp.fromDate(
  new Date(maintenant.getFullYear(), maintenant.getMonth(), maintenant.getDate() + jours, h, m));
const matiere = (nom, moduleId, prof, profNom, credits, coefficient, aTP) => ({
  nom, moduleId, enseignantId: prof, enseignantNom: profNom, promoId: 'RSS_L2',
  semestre: 'S1', credits, coefficient, aTP, statut: 'active',
});
const creneau = (jour, heure, fin, matiereNom, matiereId, salle, type, colorIdx) =>
  ({ jour, heure, fin, matiere: matiereNom, matiereId, salle, type, colorIdx });

const docs = {
  'modules/info': { nom: 'Informatique', couleur: '#4F6EF7', filiere: 'RSS', niveau: 'L2', semestre: 'S1', creditsTotal: 10 },
  'modules/sciences': { nom: 'Sciences', couleur: '#10B981', filiere: 'RSS', niveau: 'L2', semestre: 'S1', creditsTotal: 5 },
  'matieres/algo': matiere('Algorithmique', 'info', 'enseignant', 'Nadia Morel', 6, 3, true),
  'matieres/reseaux': matiere('Réseaux', 'info', 'enseignant', 'Nadia Morel', 4, 2, true),
  'matieres/maths': matiere('Mathématiques', 'sciences', 'enseignant2', 'Paul Girard', 5, 2, false),
  // Second semestre et autre promotion : rien ne doit se mélanger.
  'modules/projets': { nom: 'Projets', couleur: '#F59E0B', filiere: 'RSS', niveau: 'L2', semestre: 'S2', creditsTotal: 6 },
  'modules/cloud': { nom: 'Cloud', couleur: '#8B5CF6', filiere: 'RSS', niveau: 'L3', semestre: 'S1', creditsTotal: 6 },
  'matieres/web': { ...matiere('Développement web', 'projets', 'enseignant', 'Nadia Morel', 6, 3, true), semestre: 'S2' },
  'matieres/virtualisation': { ...matiere('Virtualisation', 'cloud', 'enseignant2', 'Paul Girard', 6, 3, true), promoId: 'RSS_L3' },
  'cours/l3': { matiereId: 'virtualisation', enseignantId: 'enseignant2', titre: 'Hyperviseurs', contenu: 'Un hyperviseur de type 1 s’exécute directement sur le matériel.', fichiers: [], statut: 'publie', createdAt: ts(-2) },
  'cours/c1': { matiereId: 'algo', enseignantId: 'enseignant', titre: 'Chapitre 1 — Complexité', contenu: 'Notation O, meilleur cas et pire cas.\n\nExemples : recherche linéaire en O(n), recherche dichotomique en O(log n).', fichiers: [], statut: 'publie', createdAt: ts(-12) },
  'cours/c2': { matiereId: 'algo', enseignantId: 'enseignant', titre: 'Chapitre 2 — Les tris', contenu: 'Tri par insertion, tri fusion, tri rapide.', fichiers: [supportTris, supportScanne], statut: 'publie', createdAt: ts(-3) },
  'cours/c3': { matiereId: 'algo', enseignantId: 'enseignant', titre: 'Chapitre 3 — Les arbres', contenu: 'Plan en cours de rédaction.', fichiers: [], statut: 'brouillon', createdAt: ts(-1) },
  'devoirs/tp1': { matiereId: 'algo', coursId: '', enseignantId: 'enseignant', promoId: 'RSS_L2', titre: 'TP 1 — Tri rapide', consigne: 'Implémentez le tri rapide et analysez sa complexité.', deadline: ts(1, 23, 59), typeNote: 'tp', createdAt: ts(-3) },
  'devoirs/td2': { matiereId: 'reseaux', coursId: '', enseignantId: 'enseignant', promoId: 'RSS_L2', titre: 'TD 2 — Adressage IP', consigne: 'Découpez le réseau 192.168.10.0/24 en quatre sous-réseaux.', deadline: ts(9, 23, 59), typeNote: 'td', createdAt: ts(-2) },
  'devoirs/dm1': { matiereId: 'maths', coursId: '', enseignantId: 'enseignant2', promoId: 'RSS_L2', titre: 'DM 1 — Matrices', consigne: 'Exercices 3 à 7.', deadline: ts(-6, 23, 59), typeNote: 'td', createdAt: ts(-20) },
  'rendus/dm1_etudiant': { devoirId: 'dm1', etudiantId: 'etudiant', texte: 'Exercices 3 à 7 résolus.', statut: 'corrige', note: 15.5, feedback: 'Raisonnement clair. Attention aux signes.', rendusAt: ts(-8), corrigeAt: ts(-2), enseignantId: 'enseignant2', matiereId: 'maths', etudiantNom: 'Sara Benali', devoirTitre: 'DM 1 — Matrices' },
  'rendus/tp1_karim': { devoirId: 'tp1', etudiantId: 'karim', texte: 'Pivot choisi au hasard, complexité moyenne O(n log n).', statut: 'rendu', rendusAt: ts(-1), enseignantId: 'enseignant', matiereId: 'algo', etudiantNom: 'Karim Cherif', devoirTitre: 'TP 1 — Tri rapide' },
  'notes/algo_etudiant': { etudiantId: 'etudiant', matiereId: 'algo', td: 14, tp: 15.5, updatedAt: ts(-4) },
  'notes/reseaux_etudiant': { etudiantId: 'etudiant', matiereId: 'reseaux', td: 8, tp: 9, updatedAt: ts(-5) },
  'notes/maths_etudiant': { etudiantId: 'etudiant', matiereId: 'maths', td: 12, examen: 13, updatedAt: ts(-6) },
  'notes/algo_karim': { etudiantId: 'karim', matiereId: 'algo', td: 11, tp: 10, examen: 9, updatedAt: ts(-4) },
  'absences/a1': { etudiantId: 'etudiant', matiereId: 'reseaux', date: ts(-7, 10, 15), justifiee: true },
  'absences/a2': { etudiantId: 'etudiant', matiereId: 'algo', date: ts(-14, 8, 30), justifiee: false },
  'edt/RSS_L2': {
    filiere: 'RSS', niveau: 'L2', version: 1, estActuelle: true, publieAt: ts(-10), semaineDu: ts(-10),
    creneaux: [
      creneau(0, '08:30', '10:00', 'Algorithmique', 'algo', 'Amphi A', 'Cours', 0),
      creneau(0, '10:15', '11:45', 'Réseaux', 'reseaux', 'Labo 2', 'TP', 1),
      creneau(1, '08:30', '10:00', 'Algorithmique', 'algo', 'Salle 12', 'TD', 0),
      creneau(2, '13:30', '15:00', 'Mathématiques', 'maths', 'Amphi B', 'Cours', 2),
      creneau(3, '10:15', '11:45', 'Algorithmique', 'algo', 'Labo 1', 'TP', 0),
      creneau(4, '08:30', '10:00', 'Réseaux', 'reseaux', 'Salle 4', 'TD', 1),
      creneau(4, '10:15', '11:45', 'Mathématiques', 'maths', 'Salle 4', 'TD', 2),
    ],
  },
  'resultats/2025-2026_S2_etudiant': {
    etudiantId: 'etudiant', semestre: 'S2', anneeUniv: '2025-2026', moyenneGenerale: 13.42, mention: 'Assez Bien',
    statut: 'Admis', publie: true, verrouille: true, credits: 30, publieAt: ts(-150),
    lignes: [
      { matiere: 'Programmation C', coefficient: 3, credits: 10, td: 14, tp: 15, exam: 12.5, moyenne: 13.45, absences: 0 },
      { matiere: 'Architecture', coefficient: 2, credits: 10, td: 12, tp: 13, exam: 13, moyenne: 12.7, absences: 1 },
      { matiere: 'Anglais', coefficient: 1, credits: 10, td: 15, tp: null, exam: 14, moyenne: 14.4, absences: 0 },
    ],
  },
  'salles/promo_RSS_L2': { nom: 'Promo L2 RSS', type: 'promo', filiere: 'RSS', niveau: 'L2', membres: [], accesNiveauxRequis: [], dernierMessage: 'Le TP de jeudi est bien en Labo 1 ?', dernierMessageAt: ts(0, 0, 5), dernierAuteurId: 'karim' },
  'salles/promo_RSS_L2/messages/m1': { salleId: 'promo_RSS_L2', auteurId: 'lina', auteurNom: 'Lina Djebbar', texte: 'Quelqu’un a commencé le TP 1 ?', epingle: false, envoieAt: ts(-1, 18, 20) },
  'salles/promo_RSS_L2/messages/m2': { salleId: 'promo_RSS_L2', auteurId: 'etudiant', auteurNom: 'Sara Benali', texte: 'Oui, la partition fonctionne déjà.', epingle: false, envoieAt: ts(-1, 18, 24) },
  'salles/promo_RSS_L2/messages/m3': { salleId: 'promo_RSS_L2', auteurId: 'karim', auteurNom: 'Karim Cherif', texte: 'Le TP de jeudi est bien en Labo 1 ?', epingle: false, envoieAt: ts(0, 0, 5) },
};
for (const [uid, prenom, nom, role, filiere, niveau, valide = true] of comptes) {
  docs[`utilisateurs/${uid}`] = {
    uid, prenom, nom, role, filiere, niveau, compteValide: valide,
    email: `${uid}@unitrack.test`, matieres: [], createdAt: ts(-100),
  };
}

const env = await initializeTestEnvironment({
  projectId: PROJET, firestore: { host: '127.0.0.1', port: 8080 },
});
// Une application encore connectée peut faire échouer le premier effacement.
for (let essai = 1; ; essai++) {
  try {
    await env.clearFirestore();
    break;
  } catch (e) {
    if (essai === 5) throw e;
    await new Promise((r) => setTimeout(r, 500));
  }
}
await env.withSecurityRulesDisabled((ctx) => Promise.all(
  Object.entries(docs).map(([chemin, d]) => setDoc(doc(ctx.firestore(), chemin), d))));
await env.cleanup();
console.log(`${comptes.length} comptes et ${Object.keys(docs).length} documents fictifs créés.`);
