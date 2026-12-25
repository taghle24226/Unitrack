// Remet les émulateurs LOCAUX à zéro, puis crée trois universités fictives en
// passant par les vraies fonctions : demande, devis, facture, règlement,
// activation, invitation, import, classe. Rien n'est écrit ailleurs que sur
// 127.0.0.1. Mot de passe de tous les comptes : demo1234
//
//   npm run demo            tout effacer et reconstruire
//   npm run vider           tout effacer
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, collection, doc, getDoc, getDocs, query, setDoc, where } from 'firebase/firestore';
import { HOTE, outils } from './outils.mjs';
import { pdf } from './pdf_demo.mjs';
import { logo } from './png_demo.mjs';

const PROJET = 'unitrack-2026'; // identifiant attendu par l'application
const o = outils(PROJET);
const STORAGE = `http://${HOTE}:9199`;
const SEAU = `${PROJET}.firebasestorage.app`;
const P = 'plateforme/v1';
const mail = (uid) => `${uid}@unitrack.test`;

const env = await initializeTestEnvironment({ projectId: PROJET, firestore: { host: HOTE, port: 8080 } });
// Une application encore connectée peut faire échouer le premier effacement.
for (let essai = 1; ; essai++) {
  try { await o.vider(); break; } catch (e) {
    if (essai === 5) throw e;
    await new Promise((r) => setTimeout(r, 500));
  }
}
await fetch(`${STORAGE}/internal/reset`, { method: 'POST' });
if (process.argv.includes('--vider')) {
  await env.cleanup();
  console.log('Émulateurs vidés.');
  process.exit(0);
}

let base, finir;
await new Promise((pret) => { env.withSecurityRulesDisabled((c) => { base = c.firestore(); pret(); return new Promise((r) => { finir = r; }); }); });
const ecrire = (docs) => Promise.all(Object.entries(docs).map(([c, d]) => setDoc(doc(base, c), d)));
const lire = async (c) => (await getDoc(doc(base, c))).data();
const courriel = async (a, sujet) => (await getDocs(query(collection(base, `${P}/courriels`), where('a', '==', a)))).docs
  .map((d) => d.data()).filter((c) => c.sujet.includes(sujet)).sort((x, y) => y.creeLe - x.creeLe)[0];

// ── Comptes ─────────────────────────────────────────────────────────────────
const NOMS = {
  proprietaire: ['Propriétaire', 'Démonstration'],
  directiona: ['Aminetou', 'Directrice-A'], directionb: ['Brahim', 'Directeur-B'],
  scolarite: ['Claire', 'Dubois'], scolariteb: ['Fatma', 'Bilal'], caisse: ['Moussa', 'Caisse'],
  enseignant: ['Nadia', 'Morel'], enseignant2: ['Paul', 'Girard'], attente: ['Omar', 'Lefevre'],
  etudiant: ['Sara', 'Benali'], karim: ['Karim', 'Cherif'], lina: ['Lina', 'Djebbar'], youcef: ['Youcef', 'Hamdi'],
  nour: ['Nour', 'Saadi'], rima: ['Rima', 'Mansouri'],
  directione: ['Khadija', 'Directrice-E'], recruteur: ['Selma', 'Recrutement'],
  mariem: ['Mariem', 'Sow'], ahmed: ['Ahmed', 'Ba'], nouveau: ['Lou', 'Nouveau'],
};
const jetons = {};
for (const [uid, [prenom, nom]] of Object.entries(NOMS)) {
  await o.compte(uid, uid === 'proprietaire' ? { telephone: '+22220000001' } : {});
  await setDoc(doc(base, `users/${uid}`), { prenom, nom, email: mail(uid), createdAt: Timestamp.now() });
}
// L'accès propriétaire passe par la même commande qu'en exploitation.
execFileSync('node', ['scripts/proprietaire.mjs', '--projet', PROJET, '--uid', 'proprietaire', '--appliquer'], {
  cwd: new URL('../functions/', import.meta.url),
  env: { ...process.env, FIRESTORE_EMULATOR_HOST: `${HOTE}:8080`, FIREBASE_AUTH_EMULATOR_HOST: `${HOTE}:9099` },
});
for (const uid of Object.keys(NOMS)) jetons[uid] = await o.connecter(mail(uid));
const moi = (uid, action, d) => o.appeler(jetons[uid], action, d);
const console_ = (action, d) => moi('proprietaire', action, d);
const accepter = async (uid, etablissement) => moi(uid, 'adhesion.accepter', { jeton: (await courriel(mail(uid), etablissement)).lien.split('/').pop() });

// ── Offres et ventes ────────────────────────────────────────────────────────
await console_('plateforme.societe', {
  nom: 'UniTrack (démonstration)', adresse: 'Nouakchott', pays: 'Mauritanie', email: 'facturation@unitrack.test', telephone: '', identifiant: '',
  banque: 'Banque fictive', compte: 'DEMO-0001', mentions: 'Document de démonstration, sans valeur.',
});
const commune = { devise: 'MRU', dureeMois: 12, graceJours: 15, retard: 'lectureSeule', essaiJours: 30, campusMax: 1 };
for (const offre of [
  { offreId: 'essentiel', nom: 'Essentiel', description: 'Classes et scolarité. Tarif fictif de démonstration.', modules: [], tranches: [{ jusqua: 300, prix: 4_000_000 }, { jusqua: 1000, prix: 9_000_000 }, { jusqua: null, prix: null }] },
  { offreId: 'pro', nom: 'Pro', description: 'Avec finances, rapports et automatisations. Tarif fictif de démonstration.', modules: ['finances', 'rapports', 'automatisations'], tranches: [{ jusqua: 500, prix: 12_000_000 }, { jusqua: 2000, prix: 30_000_000 }, { jusqua: null, prix: null }] },
  { offreId: 'entreprise', nom: 'Entreprise', description: 'Plusieurs campus et services personnalisés, sur devis.', modules: ['finances', 'rapports', 'automatisations', 'multicampus', 'assistance'], campusMax: 10, tranches: [{ jusqua: null, prix: null }] },
]) await console_('offre.enregistrer', { ...commune, ...offre });

async function demander(nom, email, offreId, etudiants, plus = {}) {
  const d = await o.appeler(null, 'public.demande', { offreId, etablissement: nom, contact: plus.contact ?? 'Direction', email, pays: 'Mauritanie', ville: 'Nouakchott', etudiants, campus: 1, ...plus });
  await o.appeler(null, 'public.confirmer', { ...d, code: (await courriel(email, 'Confirmez')).code });
  return d;
}
async function commander(nom, uid, offreId, etudiants, devis = {}, plus = {}) {
  const d = await demander(nom, mail(uid), offreId, etudiants, { contact: NOMS[uid].join(' '), ...plus });
  const v = await console_('devis.creer', { demandeId: d.demandeId, offreId, ...devis });
  const r = await o.appeler(null, 'public.devis', { ...d, devisId: v.devisId, accepte: true, conditionsAcceptees: true, signataire: NOMS[uid].join(' ') });
  return { ...d, ...r };
}
const PNG = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

// A : deux virements rapprochés à la main, puis ouverture.
const A = await commander('Université Fictive A', 'directiona', 'pro', 320);
for (const [montant, reference] of [[5_000_000, 'VIR-DEMO-A1'], [7_000_000, 'VIR-DEMO-A2']]) {
  const p = await o.appeler(null, 'public.paiement', { demandeId: A.demandeId, suivi: A.suivi, factureId: A.factureId, montant, devise: 'MRU', reference, justificatif: { base64: PNG } });
  await console_('paiement.valider', { paiementId: p.paiementId, montant });
}
// B : établissement public, ouvert sur bon de commande ; facture encore due.
const B = await commander('Université Fictive B', 'directionb', 'essentiel', 180, { demarrage: 'bonCommande', retard: 'continuite' });
await o.appeler(null, 'public.bon', { demandeId: B.demandeId, suivi: B.suivi, contratId: B.contratId, numero: 'BC-DEMO-77', date: new Date().toISOString().slice(0, 10), fichier: { base64: PNG } });
await console_('bon.traiter', { contratId: B.contratId, accepte: true });
// E : petite université qui recrute des vacataires.
const E = await commander('Université Fictive E', 'directione', 'essentiel', 90, { demarrage: 'bonCommande', retard: 'continuite' });
await o.appeler(null, 'public.bon', { demandeId: E.demandeId, suivi: E.suivi, contratId: E.contratId, numero: 'BC-DEMO-91', date: new Date().toISOString().slice(0, 10), fichier: { base64: PNG } });
await console_('bon.traiter', { contratId: E.contratId, accepte: true });
// Deux prospects : une demande à chiffrer, un règlement à rapprocher.
await demander('Institut Fictif C', 'directionc@unitrack.test', 'entreprise', 2400);
const D = await demander('École Fictive D', 'directiond@unitrack.test', 'pro', 210);
const devisD = await console_('devis.creer', { demandeId: D.demandeId, offreId: 'pro' });
const factureD = await o.appeler(null, 'public.devis', { ...D, devisId: devisD.devisId, accepte: true, conditionsAcceptees: true, signataire: 'Direction D' });
await o.appeler(null, 'public.paiement', { demandeId: D.demandeId, suivi: D.suivi, factureId: factureD.factureId, montant: 12_000_000, devise: 'MRU', reference: 'VIR-DEMO-D1', justificatif: { base64: PNG } });

const a = (await lire(`${P}/contrats/${A.contratId}`)).institutionId, b = (await lire(`${P}/contrats/${B.contratId}`)).institutionId;
const IA = `institutions/${a}`, IB = `institutions/${b}`;
await accepter('directiona', 'accès');
await accepter('directionb', 'accès');
await accepter('directione', 'accès');
const enA = (uid, action, d) => moi(uid, action, { institutionId: a, ...d });
const enB = (uid, action, d) => moi(uid, action, { institutionId: b, ...d });

// ── Établissements ──────────────────────────────────────────────────────────
for (const f of [{ code: 'RSS', nom: 'Réseau Système Sécurité', niveaux: ['L2', 'L3'] }, { code: 'DSI', nom: 'Développement Système Informatique', niveaux: ['L1'] }]) await enA('directiona', 'filiere.enregistrer', f);
await enB('directionb', 'filiere.enregistrer', { code: 'RSS', nom: 'Réseaux et Systèmes', niveaux: ['L2'] });
for (const [uid, roles] of [['scolarite', ['scolarite']], ['caisse', ['finances']], ['enseignant', ['enseignant']], ['enseignant2', ['enseignant']]]) {
  await enA('directiona', 'membre.inviter', { email: mail(uid), roles });
  await accepter(uid, 'accès');
}
for (const [uid, roles] of [['scolariteb', ['scolarite']], ['enseignant', ['enseignant']]]) {
  await enB('directionb', 'membre.inviter', { email: mail(uid), roles });
  await accepter(uid, 'Université Fictive B');
}
for (const s of ['Amphi A', 'Labo 1', 'Salle 12']) { // mêmes salles des deux côtés
  await enA('scolarite', 'structure.enregistrer', { type: 'salle', nom: s, places: 40 });
  await enB('scolariteb', 'structure.enregistrer', { type: 'salle', nom: s, places: 25 });
}
const ligne = (uid, filiere, niveau) => ({ prenom: NOMS[uid][0], nom: NOMS[uid][1], email: mail(uid), filiere, niveau });
await enA('scolarite', 'etudiants.importer', { simulation: false, lignes: [...['etudiant', 'karim', 'lina', 'youcef'].map((u) => ligne(u, 'RSS', 'L2')), ligne('nour', 'RSS', 'L3'), ligne('rima', 'DSI', 'L1')] });
await enB('scolariteb', 'etudiants.importer', { simulation: false, lignes: ['mariem', 'ahmed'].map((u) => ligne(u, 'RSS', 'L2')) });
for (const uid of ['etudiant', 'karim', 'lina', 'youcef', 'nour', 'rima', 'mariem', 'ahmed']) await accepter(uid, 'accès');
await moi('attente', 'adhesion.demander', { code: (await lire(IA)).code, role: 'enseignant' });

// ── Études ──────────────────────────────────────────────────────────────────
async function deposer(nom, octets) {
  const r = await fetch(`${STORAGE}/v0/b/${SEAU}/o?name=${encodeURIComponent(nom)}`, {
    method: 'POST', headers: { 'Content-Type': 'application/pdf', Authorization: 'Bearer owner' }, body: octets,
  });
  if (!r.ok) throw new Error(`Fichier ${nom} : ${await r.text()}`);
  return nom;
}
const corpus = JSON.parse(readFileSync(new URL('../test/donnees/corpus_ia.json', import.meta.url)));
const supportTris = await deposer(`${IA}/cours/enseignant/1700000000001_complexite-et-tris.pdf`, pdf(corpus.documents.find((d) => d.id === 'algo-tris').pages));
const supportScanne = await deposer(`${IA}/cours/enseignant/1700000000002_notes-scannees.pdf`, pdf(['', '']));

const maintenant = new Date();
const ts = (jours, h = 10, m = 0) => Timestamp.fromDate(new Date(maintenant.getFullYear(), maintenant.getMonth(), maintenant.getDate() + jours, h, m));
const matiere = (nom, moduleId, prof, credits, coefficient, aTP) => ({
  nom, moduleId, enseignantId: prof, enseignantNom: NOMS[prof].join(' '), promoId: 'RSS_L2', semestre: 'S1', credits, coefficient, aTP, statut: 'active',
});
const cours = (matiereId, titre, contenu, plus = {}) => ({ matiereId, enseignantId: 'enseignant', classeId: '', cible: 'RSS_L2', titre, contenu, fichiers: [], statut: 'publie', createdAt: ts(-20), ...plus });
const devoir = (matiereId, titre, consigne, deadline, typeNote, plus = {}) => ({
  matiereId, coursId: '', enseignantId: 'enseignant', promoId: 'RSS_L2', classeId: '', cible: 'RSS_L2', titre, consigne, deadline, typeNote, createdAt: ts(-9), ...plus,
});
const creneau = (jour, heure, fin, nom, matiereId, salle, type, colorIdx) => ({ jour, heure, fin, matiere: nom, matiereId, salle, type, colorIdx });
const edt = (creneaux) => ({ filiere: 'RSS', niveau: 'L2', version: 1, estActuelle: true, publieAt: ts(-10), semaineDu: ts(-10), creneaux });
const bareme = (d) => ({ filiere: '', semestre: '', poidsTDsansTP: 0.4, poidsExamSansTP: 0.6, creditsMinSemestre: 12, tauxAbsenceMax: 25, mentions: { tb: 16, bien: 14, ab: 12, passable: 10 }, ...d });
const salon = (texte) => ({ nom: 'Promo L2 RSS', type: 'promo', filiere: 'RSS', niveau: 'L2', membres: [], accesNiveauxRequis: [], dernierMessage: texte, dernierMessageAt: ts(0, 0, 5) });
const message = (uid, texte, envoieAt) => ({ salleId: 'promo_RSS_L2', auteurId: uid, auteurNom: NOMS[uid].join(' '), texte, epingle: false, envoieAt });

const dansA = {
  // Barèmes volontairement différents : une fuite se verrait dans les moyennes.
  'config_calcul/defaut': bareme({ poidsTD: 0.3, poidsTP: 0.2, poidsExam: 0.5, seuilMatiere: 8, seuilModule: 10, seuilSemestre: 10 }),
  'modules/info': { nom: 'Informatique', couleur: '#4F6EF7', filiere: 'RSS', niveau: 'L2', semestre: 'S1', creditsTotal: 10 },
  'modules/sciences': { nom: 'Sciences', couleur: '#10B981', filiere: 'RSS', niveau: 'L2', semestre: 'S1', creditsTotal: 5 },
  'modules/projets': { nom: 'Projets', couleur: '#F59E0B', filiere: 'RSS', niveau: 'L2', semestre: 'S2', creditsTotal: 6 },
  'modules/cloud': { nom: 'Cloud', couleur: '#8B5CF6', filiere: 'RSS', niveau: 'L3', semestre: 'S1', creditsTotal: 6 },
  'matieres/algo': matiere('Algorithmique', 'info', 'enseignant', 6, 3, true),
  'matieres/reseaux': matiere('Réseaux', 'info', 'enseignant', 4, 2, true),
  'matieres/maths': matiere('Mathématiques', 'sciences', 'enseignant2', 5, 2, false),
  'matieres/web': { ...matiere('Développement web', 'projets', 'enseignant', 6, 3, true), semestre: 'S2' },
  'matieres/virtualisation': { ...matiere('Virtualisation', 'cloud', 'enseignant2', 6, 3, true), promoId: 'RSS_L3' },
  'cours/l3': cours('virtualisation', 'Hyperviseurs', 'Un hyperviseur de type 1 s’exécute directement sur le matériel.', { enseignantId: 'enseignant2', cible: 'RSS_L3' }),
  'cours/c1': cours('algo', 'Chapitre 1 — Complexité', 'Notation O, meilleur cas et pire cas.\n\nExemples : recherche linéaire en O(n), recherche dichotomique en O(log n).', { chapitre: 'Bases' }),
  'cours/c2': cours('algo', 'Chapitre 2 — Les tris', 'Tri par insertion, tri fusion, tri rapide.', { chapitre: 'Tris', fichiers: [supportTris, supportScanne], createdAt: ts(-6) }),
  'cours/c3': cours('algo', 'Chapitre 3 — Les arbres', 'Plan en cours de rédaction.', { statut: 'brouillon', createdAt: ts(-1) }),
  'devoirs/tp1': devoir('algo', 'TP 1 — Tri rapide', 'Implémentez le tri rapide et analysez sa complexité.', ts(4, 23, 59), 'tp'),
  'devoirs/td2': devoir('reseaux', 'TD 2 — Adressage IP', 'Découpez le réseau 192.168.10.0/24 en quatre sous-réseaux.', ts(6, 23, 59), 'td'),
  'devoirs/dm1': devoir('maths', 'DM 1 — Matrices', 'Exercices 3 à 7.', ts(-6, 23, 59), 'td', { enseignantId: 'enseignant2', createdAt: ts(-20) }),
  'rendus/dm1_etudiant': { devoirId: 'dm1', etudiantId: 'etudiant', etudiantNom: 'Sara Benali', devoirTitre: 'DM 1 — Matrices', texte: 'Exercices 3 à 7 résolus.', statut: 'corrige', note: 15.5, feedback: 'Raisonnement clair. Attention aux signes.', rendusAt: ts(-7), corrigeAt: ts(-5), enseignantId: 'enseignant2', matiereId: 'maths' },
  'rendus/tp1_karim': { devoirId: 'tp1', etudiantId: 'karim', etudiantNom: 'Karim Cherif', devoirTitre: 'TP 1 — Tri rapide', texte: 'Pivot choisi au hasard, complexité moyenne O(n log n).', statut: 'rendu', rendusAt: ts(-1), enseignantId: 'enseignant', matiereId: 'algo' },
  'absences/a1': { etudiantId: 'etudiant', matiereId: 'reseaux', date: ts(-7, 10, 15), justifiee: true },
  'absences/a2': { etudiantId: 'etudiant', matiereId: 'algo', date: ts(-14, 8, 30), justifiee: false },
  'edt/RSS_L2': edt([
    creneau(0, '08:30', '10:00', 'Algorithmique', 'algo', 'Amphi A', 'Cours', 0), creneau(0, '10:15', '11:45', 'Réseaux', 'reseaux', 'Labo 1', 'TP', 1),
    creneau(1, '08:30', '10:00', 'Algorithmique', 'algo', 'Salle 12', 'TD', 0), creneau(2, '13:30', '15:00', 'Mathématiques', 'maths', 'Amphi A', 'Cours', 2),
    creneau(3, '10:15', '11:45', 'Algorithmique', 'algo', 'Labo 1', 'TP', 0), creneau(4, '08:30', '10:00', 'Réseaux', 'reseaux', 'Salle 12', 'TD', 1),
  ]),
  'resultats/2025-2026_S2_etudiant': {
    etudiantId: 'etudiant', semestre: 'S2', anneeUniv: '2025-2026', moyenneGenerale: 13.42, mention: 'Assez Bien', statut: 'Admis', publie: true, verrouille: true, credits: 30, publieAt: ts(-150),
    lignes: [
      { matiere: 'Programmation C', coefficient: 3, credits: 10, td: 14, tp: 15, exam: 12.5, moyenne: 13.45, absences: 0 },
      { matiere: 'Architecture', coefficient: 2, credits: 10, td: 12, tp: 13, exam: 13, moyenne: 12.7, absences: 1 },
      { matiere: 'Anglais', coefficient: 1, credits: 10, td: 15, tp: null, exam: 14, moyenne: 14.4, absences: 0 },
    ],
  },
  'salles/promo_RSS_L2': salon('Le TP de jeudi est bien en Labo 1 ?'),
  'salles/promo_RSS_L2/messages/m1': message('lina', 'Quelqu’un a commencé le TP 1 ?', ts(-1, 18, 20)),
  'salles/promo_RSS_L2/messages/m2': message('etudiant', 'Oui, la partition fonctionne déjà.', ts(-1, 18, 24)),
  'salles/promo_RSS_L2/messages/m3': message('karim', 'Le TP de jeudi est bien en Labo 1 ?', ts(0, 0, 5)),
};
// B : mêmes codes, mêmes noms, mêmes identifiants ; contenus reconnaissables.
const dansB = {
  'config_calcul/defaut': bareme({ poidsTD: 0.2, poidsTP: 0.2, poidsExam: 0.6, seuilMatiere: 10, seuilModule: 12, seuilSemestre: 12 }),
  'modules/info': { nom: 'Informatique', couleur: '#EF4444', filiere: 'RSS', niveau: 'L2', semestre: 'S1', creditsTotal: 12 },
  'matieres/algo': matiere('Algorithmique', 'info', 'enseignant', 8, 5, true),
  'matieres/reseaux': matiere('Réseaux', 'info', 'enseignant', 4, 1, true),
  'cours/c1': cours('algo', 'Graphes et parcours (B)', 'Parcours en largeur et en profondeur.'),
  'devoirs/tp1': devoir('algo', 'TP 1 — Graphes (B)', 'Implémentez un parcours en largeur.', ts(5, 23, 59), 'tp'),
  'edt/RSS_L2': edt([creneau(1, '08:30', '10:00', 'Algorithmique', 'algo', 'Salle 12', 'Cours', 0)]),
  'salles/promo_RSS_L2': salon('Bienvenue dans la promo de B.'),
  'salles/promo_RSS_L2/messages/m1': message('mariem', 'Bienvenue dans la promo de B.', ts(0, 0, 5)),
};
await ecrire({ ...Object.fromEntries(Object.entries(dansA).map(([c, d]) => [`${IA}/${c}`, d])), ...Object.fromEntries(Object.entries(dansB).map(([c, d]) => [`${IB}/${c}`, d])) });
const annee = (await lire(`${IA}/inscriptions/${(await lire(`${IA}/members/etudiant`)).matricule}`)).annee;
const note = (I, matiereId, uid, d) => [`${I}/notes/${matiereId}_${uid}_${annee}`, { etudiantId: uid, matiereId, anneeUniv: annee, updatedAt: ts(-4), ...d }];
await ecrire(Object.fromEntries([
  note(IA, 'algo', 'etudiant', { td: 14, tp: 15.5 }), note(IA, 'reseaux', 'etudiant', { td: 8, tp: 9 }), note(IA, 'maths', 'etudiant', { td: 12, examen: 13 }),
  note(IA, 'algo', 'karim', { td: 11, tp: 10, examen: 9 }), note(IB, 'algo', 'mariem', { td: 6, tp: 7, examen: 5 }),
]));

// ── Identité et examens ─────────────────────────────────────────────────────
await enA('directiona', 'parametres.logo', { png: logo('A', [79, 70, 229]).toString('base64') });
await enB('directionb', 'parametres.logo', { png: logo('B', [190, 60, 60]).toString('base64') });
// Semaine d'examens : un lundi, dix-huit jours au plus tôt. Les cours y sont
// suspendus, sinon la scolarité serait avertie d'un conflit de promotion.
const lundi = 18 + (8 - ts(18).toDate().getDay()) % 7;
const cleJour = (jours) => { const d = ts(jours).toDate(); return [d.getFullYear(), d.getMonth() + 1, d.getDate()].map((x) => `${x}`.padStart(2, '0')).join('-'); };
const { calendrier } = await lire(IA);
await enA('directiona', 'parametres.enregistrer', { calendrier: { ...calendrier, suspensions: [{ du: cleJour(lundi), au: cleJour(lundi + 4), nom: 'Examens du semestre' }] } });
const examen = (matiereId, jours, h, salle, plus = {}) => ({ matiereId, session: 'normale', debut: ts(jours, h).toDate().toISOString(), minutes: 120, salle, surveillantId: 'enseignant2', visible: true, ...plus });
await enA('scolarite', 'examen.enregistrer', examen('algo', lundi, 9, 'Amphi A'));
await enA('scolarite', 'examen.enregistrer', examen('maths', lundi + 1, 9, 'Amphi A', { surveillantId: 'enseignant' }));
await enA('scolarite', 'examen.enregistrer', examen('reseaux', lundi + 21, 14, 'Labo 1', { session: 'rattrapage' }));
await enA('scolarite', 'examen.enregistrer', examen('virtualisation', lundi + 2, 9, 'Salle 12', { visible: false }));
await enB('scolariteb', 'examen.enregistrer', examen('algo', lundi + 7, 9, 'Amphi A', { surveillantId: '' }));

// ── Classe, démarches et frais ──────────────────────────────────────────────
const { classeId } = await enA('enseignant', 'classe.creer', { nom: 'Algorithmique L2', matiereId: 'algo', approbation: false, groupes: ['TD1', 'TD2'] });
const { code } = await enA('enseignant', 'classe.code', { classeId, operation: 'renouveler' });
for (const uid of ['etudiant', 'karim', 'lina']) await enA(uid, 'classe.rejoindre', { code });
const support = await deposer(`${IA}/cours/enseignant/1700000000003_matrices-utiles.pdf`, pdf(corpus.documents.find((d) => d.id === 'maths-mat').pages));
const C = `${IA}/classes/${classeId}/annonces`;
const annonce = (texte, publieLe, epingle = false) => ({ texte, auteurId: 'enseignant', auteurNom: 'Nadia Morel', publieLe, commentaires: true, epingle, creeLe: ts(-3) });
await ecrire({
  [`${IA}/cours/classe1`]: cours('algo', 'Rappels de calcul matriciel', 'À relire avant le chapitre sur les graphes.', { classeId, cible: `classe_${classeId}`, chapitre: 'Rappels', fichiers: [support], createdAt: ts(-3) }),
  [`${C}/a1`]: annonce('Bienvenue dans la classe. Les rappels sont dans Ressources.', ts(-3), true),
  [`${C}/a2`]: annonce('Correction du TP 1 la semaine prochaine.', ts(5)),
  [`${C}/a1/commentaires/c1`]: { texte: 'Merci, bien reçu.', auteurId: 'karim', auteurNom: 'Karim Cherif', le: ts(-2), masque: false },
});
await enA('enseignant', 'qcm.creer', {
  classeId, cle: 'demo-tris', titre: 'Contrôle — Les tris', consigne: 'Une seule tentative.', chapitre: 'Tris', typeNote: 'td', deadline: ts(5, 23, 59).toDate().toISOString(),
  questions: [
    { enonce: 'Complexité moyenne du tri rapide ?', choix: ['O(n)', 'O(n log n)', 'O(n²)'], bonne: 1 },
    { enonce: 'Quel tri est stable ?', choix: ['Tri fusion', 'Tri rapide', 'Tri par tas'], bonne: 0 },
  ],
});
await o.appeler(null, 'public.candidature', { code: (await lire(IA)).code, prenom: 'Salma', nom: 'Candidate', email: 'salma@unitrack.test', filiere: 'RSS', niveau: 'L2', message: 'Bac scientifique.' });
await enA('etudiant', 'reclamation.deposer', { objet: 'absence', reference: 'Algorithmique', texte: 'J’étais présente au cours du 10, pouvez-vous vérifier ?' });
// Facultatif, éteint par défaut : seule A choisit de l'ouvrir. B reste sans.
await enA('directiona', 'parametres.frais', { actif: true });
const matricule = (await lire(`${IA}/members/etudiant`)).matricule;
await enA('caisse', 'frais.creer', { cle: 'inscription', matricules: [matricule], libelle: 'Frais d’inscription', echeances: [{ date: ts(-30).toDate().toISOString().slice(0, 10), montant: 300_000 }, { date: ts(60).toDate().toISOString().slice(0, 10), montant: 200_000 }] });
await enA('caisse', 'frais.encaisser', { cle: 'demo-1', fraisId: `inscription_${matricule}`, montant: 200_000, moyen: 'especes' });

// ── UniTrack Connect ────────────────────────────────────────────────────────
// Ouvert par la plateforme, puis activé par E seulement : A et B restent sans.
const e = (await lire(`${P}/contrats/${E.contratId}`)).institutionId;
const enE = (uid, action, d) => moi(uid, action, { institutionId: e, ...d });
await console_('plateforme.reseau.regler', { actif: true, cvMaxMo: 5, cvJours: 180 });
await enE('directione', 'membre.inviter', { email: mail('recruteur'), roles: ['recruteur'] });
await accepter('recruteur', 'accès');
await enE('directione', 'parametres.recrutement', { actif: true });
// Un autre domaine : ce compte ne doit pas être alerté d'une offre de réseaux.
await moi('enseignant2', 'reseau.ouvrir', {});
await moi('enseignant2', 'reseau.profil', { disciplines: ['gestion.compta'], alertes: true, langues: ['fr'], ville: 'Nouakchott' });

const codeA = (await lire(IA)).code;
finir();
await env.cleanup();
console.log(`Démonstration prête, uniquement sur ${HOTE}. Mot de passe commun : demo1234
  Console         proprietaire@unitrack.test (code du second facteur : npm run code)
  Université A    directiona, scolarite, caisse, enseignant, enseignant2, etudiant, karim, lina, youcef, nour, rima
  Université B    directionb, scolariteb, enseignant (partagé), mariem, ahmed
  Université E    directione, recruteur (cherche des vacataires)
  Sans accès      attente (demande déposée dans A), nouveau
  Codes           établissement A ${codeA}, classe Algorithmique L2 ${code}`);
process.exit(0);
