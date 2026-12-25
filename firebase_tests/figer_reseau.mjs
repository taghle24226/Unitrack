// Joue les deux parcours d'UniTrack Connect avec le vrai serveur, sur
// émulateurs, puis fige la base et les réponses pour les tests d'écran.
//   firebase emulators:exec … "node figer_reseau.mjs"   → test/donnees/reseau.json
import { createRequire } from 'node:module';
import { writeFileSync } from 'node:fs';
import { banc } from './banc.mjs';

const { initializeApp } = createRequire(new URL('../functions/package.json', import.meta.url))('firebase-admin/app');
const { getFirestore, Timestamp } = createRequire(new URL('../functions/package.json', import.meta.url))('firebase-admin/firestore');
const JOUR = 86_400_000;
const jour = (n) => new Date(Date.now() + n * JOUR).toISOString().slice(0, 10);
const attendre = async (lire, quoi) => {
  for (let i = 0; i < 150; i++) { const v = await lire(); if (v) return v; await new Promise((x) => setTimeout(x, 100)); }
  throw new Error(`Jamais arrivé : ${quoi}`);
};

const b = await banc({ storage: true });
const db = getFirestore(initializeApp({ projectId: 'demo-unitrack' }));
const R = 'reseau/v1';
const calendrier = { fuseau: 'Africa/Nouakchott', joursOuvres: [0, 1, 2, 3, 4, 5, 6], debutAnnee: '09-01', feries: [], suspensions: [], semestres: [{ code: 'S1', debut: '09-01', fin: '08-31' }] };
for (const [i, nom] of [['a', 'Université Fictive A'], ['b', 'Université Fictive B'], ['c', 'Université Fictive C']]) await b.etablissement(i, { nom, sigle: `UF${i.toUpperCase()}`, recrutement: { actif: true }, calendrier });
for (const [inst, uid, role, prenom, nom] of [
  ['a', 'reseaux', 'enseignant', 'Nadia', 'Fall'], ['c', 'reseaux', 'enseignant', 'Nadia', 'Fall'], ['a', 'reseaux2', 'enseignant', 'Cheikh', 'Diop'],
  ['a', 'compta', 'enseignant', 'Aïcha', 'Mint Ely'], ['a', 'muet', 'enseignant', 'Oumar', 'Sy'], ['b', 'eleve', 'etudiant', 'Sara', 'Ba'],
  ['b', 'agentB', 'recruteur', 'Fatma', 'Bilal'], ['b', 'agentB2', 'recruteur', 'Moussa', 'Kane'], ['c', 'agentC', 'recruteur', 'Lalla', 'Sidi'],
  ['b', 'sansDroit', 'scolarite', 'Claire', 'Dubois'], ['b', 'adminB', 'administrateur', 'Brahim', 'Salem'],
]) {
  await b.membre(inst, uid, [role], { prenom, nom });
  await b.ecrire(`users/${uid}`, { prenom, nom, email: `${uid}@unitrack.test`.toLowerCase() });
}
let n = 0;
const cle = () => `figer-${++n}`;
const appel = (uid, action, d = {}, inst = 'b') => b.dans(uid, action, d, inst);
const horloge = (decalageJours) => b.ecrire('plateforme/v1/demo/horloge', { decalageJours });

for (const [uid, disciplines, alertes] of [['reseaux', ['info.reseaux'], true], ['reseaux2', ['info'], true], ['compta', ['gestion.compta'], true], ['muet', ['info.reseaux'], false]]) {
  await appel(uid, 'reseau.ouvrir');
  await appel(uid, 'reseau.profil', { disciplines, matieres: ['Routage'], niveaux: ['L3'], alertes, langues: ['fr'], ville: 'Nouakchott', favori: true, trajetMinutes: 30, presentation: 'Dix ans d’enseignement des réseaux.' });
}
const offre = (plus) => ({
  disciplines: ['info.reseaux'], niveaux: ['L3'], type: 'reguliere', modalite: 'presentiel', langues: ['fr'], ville: 'Nouakchott', lieu: 'Bâtiment des sciences',
  limite: new Date(Date.now() + 20 * JOUR).toISOString(), cle: cle(), ...plus,
});
const publier = async (plus) => {
  const { id } = await appel('agentB', 'recrutement.offre', offre(plus));
  await appel('agentB', 'recrutement.publier', { id, version: 1 });
  return id;
};
const mardi = (debut, fin) => [{ jour: 1, debut, fin }];
const repondre = async (uid, offreId, message) => (await appel(uid, 'reseau.repondre', { offreId, message, cle: cle() })).filId;
const proposer = (uid, filId, d) => appel(uid, 'fil.proposer', { filId, cle: cle(), ...d });

// Une mission commencée il y a cinq semaines, avec des heures à valider.
await horloge(-40);
const passee = await publier({ matiere: 'Travaux pratiques réseaux', du: jour(-38), au: jour(40), plages: [{ jour: 5, debut: '08:00', fin: '10:00' }], limite: new Date(Date.now() - 30 * JOUR).toISOString() });
const filPasse = await repondre('reseaux', passee, 'Je suis libre le samedi matin.');
const pPasse = await proposer('agentB', filPasse, { du: jour(-38), au: jour(40), plages: [{ jour: 5, debut: '08:00', fin: '10:00' }] });
await appel('reseaux', 'fil.confirmer', { filId: filPasse, propositionId: pPasse.id, accepter: true });
await horloge(0);
const samedis = Array.from({ length: 36 }, (_, i) => jour(-36 + i)).filter((d) => new Date(d).getUTCDay() === 6);
await appel('reseaux', 'engagement.heures', { id: pPasse.id, date: samedis[0], minutes: 120 });
await appel('agentB', 'engagement.heures.valider', { id: pPasse.id, date: samedis[0], minutes: 90, motif: 'Départ avancé' });
await appel('reseaux', 'engagement.heures', { id: pPasse.id, date: samedis[1], minutes: 120 });

// A. L'enseignante propose le mardi de 14 h à 18 h.
const DU = jour(14), AU = jour(77);
const dispo = async (uid) => {
  const { id } = await appel(uid, 'disponibilite.enregistrer', { disciplines: ['info.reseaux'], matieres: ['Routage'], niveaux: ['L3'], ville: 'Nouakchott', langues: ['fr'], presentation: 'Dix ans d’enseignement des réseaux.', hebdoMax: 360, du: DU, au: AU, plages: mardi('14:00', '18:00'), cle: cle() });
  await appel(uid, 'disponibilite.statut', { id, statut: 'publiee' });
  return id;
};
const d1 = await dispo('reseaux'), d2 = await dispo('reseaux2');
await appel('reseaux', 'disponibilite.enregistrer', { disciplines: ['info.reseaux'], du: DU, au: AU, plages: [{ jour: 3, debut: '08:00', fin: '10:00' }], cle: cle() });

// B. L'établissement cherche une intervention en routage de 15 h à 17 h.
const o1 = await publier({ matiere: 'Routage', du: DU, au: AU, plages: mardi('15:00', '17:00'), remuneration: 250_000, uniteRemuneration: 'heure', pieces: ['CV', 'Diplôme'], details: 'Groupe de 25 étudiants.', volumeHebdo: 120 });
const o2 = await publier({ matiere: 'Commutation', du: jour(3), au: jour(3), type: 'remplacement', reponseHeures: 48, plages: [{ date: jour(3), debut: '08:00', fin: '10:00' }] });
await appel('agentB', 'recrutement.offre', offre({ matiere: 'Sécurité des réseaux', du: DU, au: AU, plages: [], flexible: true }));
await appel('agentB', 'recrutement.offre', offre({ matiere: 'Modèle réseaux', du: DU, au: AU, plages: mardi('08:00', '10:00'), modele: true }));
const o3 = await publier({ matiere: 'Réseaux sans fil', du: DU, au: AU, plages: mardi('10:00', '12:00'), modalite: 'distance' });
await attendre(async () => !(await db.collection(`${R}/boites/reseaux/notifications`).where('lien.id', '==', o3).get()).empty, 'alerte à périmer');
await appel('agentB', 'recrutement.cloturer', { id: o3, statut: 'annulee' });

const filId = await repondre('reseaux', o1, 'Bonjour, je suis libre le mardi après-midi.');
const { id: cv } = await appel('reseaux', 'cv.deposer', { nom: 'cv-nadia-fall.pdf', base64: Buffer.from('%PDF-1.4\n1 0 obj<</Type/Catalog>>endobj\n%%EOF').toString('base64'), cle: cle() });
await attendre(async () => (await b.lire(`${R}/cvs/${cv}`)).statut === 'sain', 'analyse du CV');
const { id: partageId } = await appel('reseaux', 'cv.partager', { cvId: cv, filId, confirme: true });
await appel('agentB', 'cv.ouvrir', { partageId });
await appel('agentB', 'fil.envoyer', { filId, texte: 'Merci. Pouvez-vous venir de 16 h à 18 h ?', cle: cle() });
const entretien = await appel('agentB', 'fil.entretien', { filId, cle: cle(), creneaux: [2, 3].map((i) => ({ debut: `${jour(i)}T10:00:00.000Z`, minutes: 30 })), lien: 'https://visio.test/routage' });
const p1 = await proposer('agentB', filId, { du: DU, au: AU, plages: mardi('16:00', '18:00') });
await appel('agentB', 'fil.compteRendu', { filId, texte: 'Profil solide, à confirmer.' });
await appel('agentB', 'fil.favori', { filId, actif: true });
// Demande de contact encore sans réponse.
const { filId: contact } = await appel('agentB', 'recrutement.contacter', { disponibiliteId: d2, offreId: o1, message: 'Votre profil nous intéresse.', cle: cle() });
await appel('reseaux2', 'reseau.marquer', { id: o1, marque: 'sauvee' }).catch(() => appel('reseaux2', 'reseau.marquer', { id: o1, marque: 'sauvegardee' }));
await appel('reseaux', 'fil.signaler', { filId: filPasse, motif: 'autre' });
await appel('compta', 'aide.demander', { cle: 'aide-1', message: 'La liste des offres reste vide.', parcours: 'opportunites', consentement: true, version: '1.0.0', plateforme: 'web', ecran: '/enseignant/opportunites', reference: 'UT-ABCDEFGH' });
await attendre(async () => (await db.collection(`${R}/boites/reseaux/notifications`).get()).size > 3, 'avis');
await attendre(async () => (await db.collection('file_attente').where('statut', '==', 'attente').where('prochainLe', '<=', new Date()).get()).empty, 'file vide');

const mois = jour(0).slice(0, 7), reponses = {};
const noter = async (uid, action, d = {}, inst = 'b') => {
  const id = d.id ?? d.filId ?? '';
  reponses[`${uid}|${action}|${id}`] = await appel(uid, action, d, inst);
};
for (const uid of ['reseaux', 'reseaux2']) {
  await noter(uid, 'reseau.etat');
  for (const id of [o1, o2, o3]) await noter(uid, 'reseau.offre', { id });
  await noter(uid, 'agenda.lire', { du: jour(-7), au: jour(80) });
  await noter(uid, 'agenda.suggerer');
  await noter(uid, 'reseau.heures', { mois });
  await noter(uid, 'disponibilite.apercu', { cible: 'tous' });
}
for (const [uid, fils] of [['reseaux', [filId, filPasse]], ['reseaux2', [contact]], ['agentB', [filId, filPasse, contact]]]) for (const f of fils) await noter(uid, 'fil.lire', { filId: f });
await noter('reseaux', 'fil.verifier', { filId, propositionId: p1.id });
await noter('agentB', 'recrutement.disponibilite', { id: d1 });
await noter('agentB', 'recrutement.disponibilite', { id: d2 });
await noter('agentB', 'recrutement.apercu', { id: o1 });
await noter('agentB', 'recrutement.bord');
await noter('agentB', 'recrutement.heures', { mois });
await noter('adminB', 'recrutement.recruteurs');
await b.ecrire('plateforme/v1/equipe/pdg', { email: 'pdg@unitrack.test', actif: true, permissions: ['proprietaire'] });
await b.o.compte('pdg', { telephone: '+22220000009' });
b.jetons.pdg = await b.o.connecter('pdg@unitrack.test');
await noter('pdg', 'plateforme.reseau');
reponses['pdg|plateforme.technique|'] = await appel('pdg', 'plateforme.technique');

const simple = (v) => {
  if (v instanceof Timestamp) return { $date: v.toMillis() };
  if (Array.isArray(v)) return v.map(simple);
  if (v && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, simple(x)]));
  return v;
};
const base = {}, IGNOREES = new Set(['envois_simules', 'appareils']);
const copier = async (ref) => {
  const s = await ref.get();
  if (s.exists) base[ref.path] = simple(s.data());
  for (const c of await ref.listCollections()) if (!IGNOREES.has(c.id)) for (const x of await c.listDocuments()) await copier(x);
};
await copier(db.doc(R));
for (const c of ['institutions', 'users']) for (const x of await db.collection(c).listDocuments()) await copier(x);
const ids = { o1, o2, o3, d1, d2, filId, filPasse, contact, cv, partageId, entretien: entretien.id, p1: p1.id, mission: pPasse.id, avecHeures: samedis[1] };
writeFileSync(new URL('../test/donnees/reseau.json', import.meta.url), `${JSON.stringify({ jour: jour(0), ids, base, reponses }, null, 1)}\n`);
console.log(`Figé : ${Object.keys(base).length} documents, ${Object.keys(reponses).length} réponses.`);
await b.fermer();
process.exit(0);
