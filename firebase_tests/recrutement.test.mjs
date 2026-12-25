// UniTrack Connect, sur émulateurs : trois universités fictives, deux flux
// symétriques, messagerie privée, CV, réservation et droits.
import assert from 'node:assert/strict';
import { after, before, describe, test } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, orderBy, query, setDoc, where } from 'firebase/firestore';
import { getBytes, ref, uploadBytes } from 'firebase/storage';
import { banc, refuse } from './banc.mjs';

let b, r;
const R = 'reseau/v1';
const jour = (n) => new Date(Date.now() + n * 86_400_000).toISOString().slice(0, 10);
const DU = jour(7), AU = jour(77), LIMITE = new Date(Date.now() + 20 * 86_400_000).toISOString();
/** Dates réelles d'un jour de semaine (0 = lundi) dans la période d'essai. */
const dates = (j) => Array.from({ length: 71 }, (_, i) => jour(7 + i)).filter((d) => (new Date(d).getUTCDay() + 6) % 7 === j);
const mardi = (debut, fin) => [{ jour: 1, debut, fin }];
export const attendre = async (lire, quoi) => {
  for (let i = 0; i < 150; i++) { const v = await lire(); if (v) return v; await new Promise((x) => setTimeout(x, 100)); }
  throw new Error(`Jamais arrivé : ${quoi}`);
};
let n = 0;
const cle = () => `cle-${++n}-${Date.now()}`;
const appel = (uid, action, d = {}, inst = 'b') => b.dans(uid, action, d, inst);
const avis = async (uid, type) => (await getDocs(collection(b.base, `${R}/boites/${uid}/notifications`))).docs.map((x) => ({ id: x.id, ...x.data() })).filter((x) => !type || x.type === type);
const compter = async (chemin, ...f) => (await getDocs(query(collection(b.base, `${R}/${chemin}`), ...f))).size;
/** La file est vide : ce qui n'est pas arrivé n'arrivera plus. */
const calme = () => attendre(async () => (await getDocs(query(collection(b.base, 'file_attente'), where('statut', '==', 'attente'), where('prochainLe', '<=', new Date())))).empty, 'file vide');
const offre = (plus = {}) => ({
  disciplines: ['info.reseaux'], matiere: 'Routage', niveaux: ['L3'], type: 'reguliere', du: DU, au: AU, plages: mardi('15:00', '17:00'), modalite: 'presentiel', langues: ['fr'], limite: LIMITE, cle: cle(), ...plus,
});
const publierOffre = async (plus = {}, agent = 'agentB', inst = 'b') => {
  const { id } = await appel(agent, 'recrutement.offre', offre(plus), inst);
  await appel(agent, 'recrutement.publier', { id, version: 1 }, inst);
  return id;
};
const dispo = (plus = {}) => ({ disciplines: ['info.reseaux'], matieres: ['Réseaux'], niveaux: ['L3'], ville: 'Nouakchott', langues: ['fr'], du: DU, au: AU, plages: mardi('14:00', '18:00'), cle: cle(), ...plus });
const publierDispo = async (uid, plus) => {
  const { id } = await appel(uid, 'disponibilite.enregistrer', dispo(plus));
  await appel(uid, 'disponibilite.statut', { id, statut: 'publiee' });
  return id;
};
const pdf = (plus = '') => Buffer.from(`%PDF-1.4\n1 0 obj<</Type/Catalog>>endobj\n${plus}\n%%EOF`).toString('base64');

before(async () => {
  b = await banc({ storage: true });
  r = (id) => doc(b.base, `${R}/${id}`);
  const calendrier = { fuseau: 'Africa/Nouakchott', joursOuvres: [0, 1, 2, 3, 4, 5, 6], debutAnnee: '09-01', feries: [], suspensions: [], semestres: [{ code: 'S1', debut: '09-01', fin: '08-31' }] };
  for (const i of ['a', 'b', 'c']) await b.etablissement(i, { recrutement: { actif: true }, calendrier });
  await b.membre('a', 'reseaux', ['enseignant']);
  await b.membre('c', 'reseaux', ['enseignant']);
  await b.membre('a', 'reseaux2', ['enseignant']);
  await b.membre('a', 'compta', ['enseignant']);
  await b.membre('a', 'muet', ['enseignant']);
  await b.membre('b', 'eleve', ['etudiant']);
  await b.membre('b', 'agentB', ['recruteur']);
  await b.membre('b', 'agentB2', ['recruteur']);
  await b.membre('c', 'agentC', ['recruteur']);
  await b.membre('b', 'sansDroit', ['scolarite']);
  await b.membre('b', 'adminB', ['administrateur']);
  for (const [uid, disciplines, alertes] of [['reseaux', ['info.reseaux'], true], ['reseaux2', ['info'], true], ['compta', ['gestion.compta'], true], ['muet', ['info.reseaux'], false]]) {
    await appel(uid, 'reseau.ouvrir');
    await appel(uid, 'reseau.profil', { disciplines, alertes, langues: ['fr'], ville: 'Nouakchott' });
  }
});
after(() => b.fermer());

describe('L\'enseignant propose ses heures', () => {
  let id;
  test('B, choisie, est prévenue ; C ne reçoit rien', async () => {
    const ap = await appel('reseaux', 'disponibilite.apercu', { cible: 'choisis', institutions: ['b'] });
    assert.deepEqual(ap.etablissements.filter((e) => e.prevenu).map((e) => e.id), ['b']);
    id = await publierDispo('reseaux', { cible: 'choisis', institutions: ['b'] });
    await attendre(async () => (await avis('agentB', 'disponibilite')).length === 1 && (await avis('agentB2', 'disponibilite')).length === 1, 'alerte de B');
    await calme();
    for (const u of ['agentC', 'sansDroit', 'adminB', 'eleve']) assert.equal((await avis(u)).length, 0, u);
    assert.equal(await b.lire(`${R}/equipes/c/disponibilites/${id}`), undefined);
  });
  test('la fiche ne dit ni l\'employeur, ni les autres destinataires', async () => {
    const f = await b.lire(`${R}/equipes/b/disponibilites/${id}`);
    assert.deepEqual(f.origines, []);
    for (const k of ['uid', 'institutions', 'exclus', 'cible']) assert.ok(!(k in f), k);
    const F = (u) => getDoc(doc(b.F(u), `${R}/equipes/b/disponibilites/${id}`));
    await assertSucceeds(F('agentB'));
    for (const u of ['agentC', 'sansDroit', 'adminB', 'eleve', 'compta']) await assertFails(F(u));
    await assertFails(getDoc(doc(b.F('agentB'), `${R}/disponibilites/${id}`)));
    await assertFails(getDoc(doc(b.F('agentB'), `${R}/profils/reseaux`)));
    await assertFails(getDoc(doc(b.F('agentB'), 'institutions/a/members/reseaux')));
  });
  test('« tous » ne prévient jamais ses propres employeurs', async () => {
    const ap = await appel('reseaux', 'disponibilite.apercu', { cible: 'tous' });
    assert.deepEqual(ap.etablissements.map((e) => [e.id, e.prevenu]).sort(), [['a', false], ['b', true], ['c', false]]);
  });
  test('correction sans nouvelle alerte ; pause et retrait effacent la fiche', async () => {
    await appel('reseaux', 'disponibilite.enregistrer', { ...dispo({ cible: 'choisis', institutions: ['b'], presentation: 'Dix ans' }), id });
    await attendre(async () => (await b.lire(`${R}/equipes/b/disponibilites/${id}`))?.presentation === 'Dix ans', 'correction');
    await calme();
    assert.equal((await avis('agentB', 'disponibilite')).length, 1);
    await appel('reseaux', 'disponibilite.statut', { id, statut: 'pause' });
    await attendre(async () => !(await b.lire(`${R}/equipes/b/disponibilites/${id}`)), 'fiche effacée');
    await calme();
    assert.equal((await avis('agentB', 'disponibilite'))[0].caduque, true);
    // Une ancienne alerte montre l'état actuel et ne permet plus d'écrire.
    assert.equal((await appel('agentB', 'recrutement.disponibilite', { id })).fiche, null);
    await refuse(appel('agentB', 'recrutement.contacter', { disponibiliteId: id, message: 'Bonjour', cle: cle() }), 'disponibilite-close');
    await appel('reseaux', 'disponibilite.statut', { id, statut: 'publiee' });
    await attendre(async () => (await avis('agentB', 'disponibilite')).length === 2, 'nouvelle alerte après remise en ligne');
  });
  test('un étudiant et un agent sans droit ne peuvent rien publier', async () => {
    await refuse(appel('eleve', 'reseau.ouvrir'), 'affiliation');
    await refuse(appel('sansDroit', 'recrutement.offre', offre()), 'interdit');
    await b.membre('b', 'cumul', ['etudiant', 'recruteur']);
    await refuse(appel('cumul', 'recrutement.offre', offre()), 'interdit');
    await assertFails(setDoc(doc(b.F('reseaux'), `${R}/profils/reseaux`), { verifie: true }));
  });
});

describe('L\'établissement cherche un enseignant', () => {
  let id;
  test('une alerte par personne, même avec deux universités ; les autres ne sont pas sollicités', async () => {
    const cree = await appel('agentB', 'recrutement.offre', offre());
    id = cree.id;
    assert.equal((await appel('agentB', 'recrutement.apercu', { id })).abonnes, 2);
    await Promise.all([1, 2, 3].map(() => appel('agentB', 'recrutement.publier', { id, version: 1 })));
    await attendre(async () => (await avis('reseaux', 'offre')).length && (await avis('reseaux2', 'offre')).length, 'alerte offre');
    await calme();
    assert.equal((await avis('reseaux', 'offre')).length, 1);
    for (const u of ['compta', 'muet', 'eleve']) assert.equal((await avis(u)).length, 0, u);
  });
  test('republier n\'alerte pas ; une nouvelle version alerte une fois, dans le même avis', async () => {
    await appel('agentB', 'recrutement.publier', { id, version: 1 });
    await appel('agentB', 'recrutement.offre', { ...offre({ matiere: 'Routage avancé' }), id });
    await refuse(appel('agentB', 'recrutement.publier', { id, version: 3 }), 'version-offre');
    await appel('reseaux', 'reseau.lu', {});
    await appel('agentB', 'recrutement.publier', { id, version: 2 });
    const a = await attendre(async () => (await avis('reseaux', 'offre')).find((x) => x.rang === 2), 'version 2');
    assert.deepEqual([a.lu, a.detail.titre, (await avis('reseaux', 'offre')).length], [false, 'Routage avancé', 1]);
  });
  test('correspondance expliquée : deux heures communes, et rien d\'écarté', async () => {
    const x = await appel('reseaux', 'reseau.offre', { id });
    assert.deepEqual(x.correspondance.creneaux.map((m) => [m.jour, m.debut, m.fin]), [[1, '15:00', '17:00']]);
    assert.deepEqual([x.correspondance.minutesParSemaine, x.correspondance.disciplines, x.correspondance.connue], [120, ['info.reseaux'], true]);
    const y = await appel('reseaux2', 'reseau.offre', { id });
    assert.deepEqual([y.correspondance.connue, y.correspondance.aConfirmer], [false, ['horaires']]);
    const d = (await getDocs(collection(b.base, `${R}/equipes/b/disponibilites`))).docs[0].id;
    const z = await appel('agentB', 'recrutement.disponibilite', { id: d });
    assert.equal(z.offres.find((o) => o.id === id).minutesParSemaine, 120);
  });
  test('les règles : offre publiée pour un enseignant vérifié, brouillon pour personne d\'autre', async () => {
    const lire = (u, i) => getDoc(doc(b.F(u), `${R}/offres/${i}`));
    await assertSucceeds(lire('reseaux', id));
    for (const u of ['eleve', 'agentC', 'sansDroit']) await assertFails(lire(u, id));
    const br = (await appel('agentB', 'recrutement.offre', offre())).id;
    await assertFails(lire('reseaux', br));
    await assertSucceeds(lire('agentB2', br));
    await assertSucceeds(getDocs(query(collection(b.F('reseaux'), `${R}/offres`), where('statut', '==', 'publiee'), orderBy('publieeLe', 'desc'))));
    await refuse(appel('agentC', 'recrutement.cloturer', { id, statut: 'annulee' }, 'c'), 'introuvable');
  });
  test('double clic, deux appareils et reprise : une candidature, un fil, un avis', async () => {
    const c = cle();
    const rs = await Promise.all([
      ...[1, 2, 3].map(() => appel('reseaux', 'reseau.repondre', { offreId: id, message: 'Je suis disponible', cle: c })),
      ...[1, 2].map(() => appel('reseaux', 'reseau.repondre', { offreId: id, message: 'Je suis disponible', cle: cle() })),
    ]);
    assert.equal(new Set(rs.map((x) => x.filId)).size, 1);
    await calme();
    assert.equal(await compter('fils', where('offreId', '==', id)), 1);
    assert.equal(await compter('candidatures', where('offreId', '==', id)), 1);
    assert.equal((await b.lire(`${R}/offres/${id}`)).reponses, 1);
    assert.equal((await avis('agentB', 'candidature')).length, 1);
    assert.equal((await getDocs(collection(b.base, `${R}/fils/${rs[0].filId}/messages`))).size, 1);
  });
  test('l\'enseignant et l\'établissement cliquent en même temps : un seul fil', async () => {
    const o = await publierOffre({ matiere: 'Commutation' });
    const d = (await getDocs(collection(b.base, `${R}/equipes/b/disponibilites`))).docs[0].id;
    const [x, y] = await Promise.all([
      appel('reseaux', 'reseau.repondre', { offreId: o, message: 'Bonjour', cle: cle() }),
      appel('agentB', 'recrutement.contacter', { disponibiliteId: d, offreId: o, message: 'Bonjour', cle: cle() }),
    ]);
    assert.equal(x.filId, y.filId);
    assert.equal(await compter('fils', where('offreId', '==', o)), 1);
  });
  test('offre annulée : plus d\'alerte valable, plus de réponse, candidats prévenus', async () => {
    const o = await publierOffre({ matiere: 'Supervision' });
    await attendre(async () => (await avis('reseaux2', 'offre')).some((x) => x.lien.id === o), 'alerte');
    const { filId } = await appel('reseaux', 'reseau.repondre', { offreId: o, message: 'Bonjour', cle: cle() });
    await appel('agentB', 'recrutement.cloturer', { id: o, statut: 'annulee' });
    await attendre(async () => (await avis('reseaux2', 'offre')).find((x) => x.lien.id === o).caduque, 'alerte caduque');
    await attendre(async () => (await avis('reseaux', 'offre-retiree')).some((x) => x.lien.id === filId), 'candidat prévenu');
    await refuse(appel('reseaux2', 'reseau.repondre', { offreId: o, message: 'Bonjour', cle: cle() }), 'offre-close');
    assert.equal((await appel('reseaux2', 'reseau.offre', { id: o })).offre.statut, 'annulee');
  });
});

describe('Discussion et CV', () => {
  let filId, d;
  const fil = (u) => getDoc(doc(b.F(u), `${R}/fils/${filId}`));
  test('demande de contact : l\'enseignant accepte avant de discuter', async () => {
    d = await publierDispo('reseaux2', { cible: 'choisis', institutions: ['b', 'c'], plages: [{ jour: 3, debut: '08:00', fin: '12:00' }] });
    await attendre(async () => b.lire(`${R}/equipes/b/disponibilites/${d}`), 'fiche');
    filId = (await appel('agentB', 'recrutement.contacter', { disponibiliteId: d, message: 'Seriez-vous libre ?', cle: cle() })).filId;
    await refuse(appel('agentB', 'fil.envoyer', { filId, texte: 'Encore', cle: cle() }), 'contact-attente');
    await attendre(async () => (await avis('reseaux2', 'contact')).length, 'avis de contact');
    await refuse(appel('agentB', 'fil.accepter', { filId, accepter: true }), 'contact-attente');
    await appel('reseaux2', 'fil.accepter', { filId, accepter: true });
    const c = cle();
    await Promise.all([1, 2].map(() => appel('reseaux2', 'fil.envoyer', { filId, texte: 'Oui, le jeudi', cle: c })));
    const m = await getDocs(query(collection(b.F('agentB'), `${R}/fils/${filId}/messages`), orderBy('n')));
    assert.deepEqual(m.docs.map((x) => [x.get('n'), x.get('cote'), x.get('type')]), [[1, 'etablissement', 'texte'], [2, 'enseignant', 'systeme'], [3, 'enseignant', 'texte']]);
  });
  test('personne d\'autre ne lit le fil : collègue non affecté, autre établissement, étudiant', async () => {
    await assertSucceeds(fil('agentB'));
    await assertSucceeds(fil('reseaux2'));
    for (const u of ['agentB2', 'agentC', 'adminB', 'sansDroit', 'eleve', 'reseaux']) {
      await assertFails(fil(u));
      await assertFails(getDocs(collection(b.F(u), `${R}/fils/${filId}/messages`)));
      await refuse(appel(u, 'fil.envoyer', { filId, texte: 'Intrus', cle: cle() }), 'interdit');
    }
    // Aucun accès pédagogique n'est né de la discussion.
    assert.equal(await b.lire('institutions/b/members/reseaux2'), undefined);
  });
  test('un message : un avis par fil, sans contenu, et lu une fois ouvert', async () => {
    await calme();
    const a = await avis('agentB', 'message');
    assert.equal(a.filter((x) => x.lien.id === filId).length, 1);
    assert.doesNotMatch(JSON.stringify(a), /jeudi/);
    await appel('agentB', 'fil.lu', { filId, n: 3 });
    assert.equal((await b.lire(`${R}/boites/agentB/notifications/message-${filId}`)).lu, true);
    // Lecture : montrée seulement si la personne l'a permis.
    assert.deepEqual((await b.lire(`${R}/fils/${filId}`)).vu, {});
    await assertFails(getDoc(doc(b.F('reseaux2'), `${R}/boites/agentB/fils/${filId}`)));
  });
  test('appareils : avis neutre à l\'écran, jeton invalide retiré, compte changé', async () => {
    await appel('agentB', 'reseau.appareil', { jeton: 'tel-1', plateforme: 'android' });
    await appel('agentB', 'reseau.appareil', { jeton: 'invalide-2', plateforme: 'ios', langue: 'ar' });
    await appel('reseaux2', 'fil.envoyer', { filId, texte: 'Salaire et téléphone privés', cle: cle() });
    const s = await attendre(async () => { const x = await getDocs(query(collection(b.base, `${R}/envois_simules`), where('uid', '==', 'agentB'))); return x.size >= 2 && x; }, 'envois');
    s.docs.forEach((x) => assert.doesNotMatch(JSON.stringify(x.data()), /privés|Université|Routage|Réseaux/));
    await calme();
    assert.deepEqual((await getDocs(query(collection(b.base, `${R}/appareils`), where('uid', '==', 'agentB')))).docs.map((x) => x.get('jeton')), ['tel-1']);
    await appel('agentB2', 'reseau.appareil', { jeton: 'tel-1', plateforme: 'android' });
    assert.equal(await compter('appareils', where('uid', '==', 'agentB')), 0);
    await assertFails(getDocs(query(collection(b.F('agentB2'), `${R}/appareils`), where('uid', '==', 'agentB2'))));
  });

  let cv, partage;
  const lireCv = async (u, x) => { const t = await b.o.telecharger((await appel(u, 'cv.ouvrir', x)).billet); return t.status === 200 ? t.text() : t.status; };
  test('dépôt : format vérifié, contenu actif refusé, analyse avant tout envoi', async () => {
    const depot = (base64) => appel('reseaux2', 'cv.deposer', { nom: 'cv.pdf', base64, cle: cle() });
    await refuse(depot(Buffer.from('<html>').toString('base64')), 'cv-format');
    await refuse(depot(pdf('2 0 obj<</S/J#61vaScript/JS(app.alert)>>endobj')), 'cv-actif');
    await refuse(depot(Buffer.alloc(6 * 1024 * 1024).toString('base64')), 'invalide');
    await refuse(appel('eleve', 'cv.deposer', { nom: 'cv.pdf', base64: pdf(), cle: cle() }), 'affiliation');
    const infecte = (await depot(pdf('UNITRACK-FICHIER-INFECTE-DE-TEST'))).id;
    await attendre(async () => (await b.lire(`${R}/cvs/${infecte}`)).statut === 'rejete', 'rejet');
    await refuse(appel('reseaux2', 'cv.partager', { cvId: infecte, filId, confirme: true }), 'cv-attente');
    cv = (await depot(pdf('version choisie'))).id;
    await attendre(async () => (await b.lire(`${R}/cvs/${cv}`)).statut === 'sain', 'analyse');
  });
  test('le recruteur affecté lit la version choisie ; les tiers jamais', async () => {
    await refuse(appel('reseaux2', 'cv.partager', { cvId: cv, filId, confirme: false }), 'confirmation');
    partage = (await appel('reseaux2', 'cv.partager', { cvId: cv, filId, confirme: true })).id;
    assert.match(await lireCv('agentB', { partageId: partage }), /version choisie/);
    for (const u of ['agentB2', 'agentC', 'adminB', 'eleve', 'reseaux']) {
      await refuse(appel(u, 'cv.ouvrir', { partageId: partage }), 'interdit');
      await refuse(appel(u, 'cv.ouvrir', { cvId: cv }), 'interdit');
      await assertFails(getDoc(doc(b.F(u), `${R}/partages/${partage}`)));
    }
    const acces = await getDocs(collection(b.F('reseaux2'), `${R}/partages/${partage}/acces`));
    assert.deepEqual(acces.docs.map((x) => x.get('nom')), ['agentB Test']);
    await assertFails(getDoc(doc(b.F('agentB'), `${R}/cvs/${cv}`)));
  });
  test('révocation : lien déjà remis coupé, puis nouvel accès refusé', async () => {
    const { billet } = await appel('agentB', 'cv.ouvrir', { partageId: partage });
    await appel('reseaux2', 'cv.revoquer', { id: partage });
    assert.equal((await b.o.telecharger(billet)).status, 403);
    await refuse(appel('agentB', 'cv.ouvrir', { partageId: partage }), 'cv-retire');
    await appel('reseaux2', 'cv.partager', { cvId: cv, filId, confirme: true });
    assert.match(await lireCv('agentB', { partageId: partage }), /version choisie/);
  });
  test('entretien : créneaux au choix, compte rendu invisible pour l\'enseignant', async () => {
    const e = await appel('agentB', 'fil.entretien', { filId, cle: cle(), creneaux: [1, 2].map((i) => ({ debut: new Date(Date.now() + i * 86_400_000).toISOString(), minutes: 30 })), lien: 'https://visio.test/x' });
    await refuse(appel('agentB', 'fil.entretien.repondre', { filId, entretienId: e.id, choix: 0 }), 'entretien-clos');
    await appel('reseaux2', 'fil.entretien.repondre', { filId, entretienId: e.id, choix: 1 });
    assert.equal((await b.lire(`${R}/fils/${filId}/entretiens/${e.id}`)).statut, 'accepte');
    await appel('agentB', 'fil.compteRendu', { filId, texte: 'Avis interne' });
    await assertFails(getDoc(doc(b.F('reseaux2'), `${R}/fils/${filId}/internes/compteRendu`)));
    assert.equal((await appel('reseaux2', 'fil.lire', { filId })).compteRendu, '');
    await refuse(appel('reseaux2', 'fil.compteRendu', { filId, texte: 'x' }), 'etat');
  });
  test('affectation : jamais soi-même ; agent révoqué, fil fermé pour lui et transmis', async () => {
    await refuse(appel('agentB2', 'recrutement.affecter', { filId, recruteurs: ['agentB2'] }), 'interdit');
    await refuse(appel('adminB', 'recrutement.affecter', { filId, recruteurs: ['adminB'] }), 'soi-meme');
    await refuse(appel('adminB', 'recrutement.affecter', { filId, recruteurs: ['sansDroit'] }), 'recruteurs');
    await b.membre('b', 'agentB', ['scolarite']);
    await assertFails(fil('agentB'));
    await refuse(appel('agentB', 'cv.ouvrir', { partageId: partage }), 'interdit');
    await attendre(async () => (await avis('adminB', 'a-affecter')).length, 'administration prévenue');
    await appel('adminB', 'recrutement.affecter', { filId, recruteurs: ['agentB2'] });
    await assertSucceeds(fil('agentB2'));
    assert.match(await lireCv('agentB2', { partageId: partage }), /version choisie/);
    await b.membre('b', 'agentB', ['recruteur']);
    await assertFails(fil('agentB'));
  });
  test('blocage : discussion, CV et nouveaux contacts coupés', async () => {
    await appel('reseaux2', 'fil.signaler', { filId, motif: 'demande-argent' });
    await appel('reseaux2', 'fil.bloquer', { filId, bloquer: true });
    await refuse(appel('agentB2', 'fil.envoyer', { filId, texte: 'Allô', cle: cle() }), 'fil-ferme');
    await refuse(appel('agentB2', 'cv.ouvrir', { partageId: partage }), 'cv-retire');
    await refuse(appel('agentB2', 'fil.bloquer', { filId, bloquer: false }), 'fil-ferme');
    await refuse(appel('agentB2', 'recrutement.contacter', { disponibiliteId: d, message: 'Bonjour', cle: cle() }), 'contact-impossible');
    const o = await publierOffre({ matiere: 'Après blocage' });
    await attendre(async () => (await avis('reseaux', 'offre')).some((x) => x.lien.id === o), 'offre');
    await calme();
    assert.ok(!(await avis('reseaux2', 'offre')).some((x) => x.lien.id === o));
    await appel('reseaux2', 'cv.supprimer', { id: cv });
    assert.equal(await b.lire(`${R}/cvs/${cv}`), undefined);
  });
});

describe('Horaires et réservation', () => {
  const discuter = async (plus, agent = 'agentB', inst = 'b', uid = 'reseaux') => {
    const o = await publierOffre({ matiere: `Mission ${cle()}`, ...plus }, agent, inst);
    return { o, filId: (await appel(uid, 'reseau.repondre', { offreId: o, message: 'Bonjour', cle: cle() })).filId };
  };
  const proposer = (u, filId, plages, plus = {}) => appel(u, 'fil.proposer', { filId, cle: cle(), du: DU, au: AU, plages, ...plus });

  test('exemple de la mission : B propose 16-18, accord des deux, 14-16 reste offert', async () => {
    const { o, filId } = await discuter();
    const p = await proposer('agentB', filId, mardi('16:00', '18:00'));
    await refuse(appel('agentB', 'fil.confirmer', { filId, propositionId: p.id, accepter: true }), 'accord-attendu');
    assert.equal((await appel('reseaux', 'fil.verifier', { filId, propositionId: p.id })).libre, true);
    await Promise.all([1, 2, 3].map(() => appel('reseaux', 'fil.confirmer', { filId, propositionId: p.id, accepter: true })));
    assert.equal(await compter('engagements', where('filId', '==', filId)), 1);
    const s = (await getDocs(query(collection(b.base, `${R}/disponibilites`), where('uid', '==', 'reseaux'), where('statut', '==', 'publiee')))).docs[0];
    assert.deepEqual(s.get('libres').map((x) => [x.debut, x.fin]), [['14:00', '16:00']]);
    await attendre(async () => (await b.lire(`${R}/equipes/b/disponibilites/${s.id}`)).libres[0].fin === '16:00', 'fiche recalculée');
    assert.equal((await b.lire(`${R}/offres/${o}`)).statut, 'publiee');
    const ag = await appel('reseaux', 'agenda.lire', { du: DU, au: AU });
    assert.equal(ag.evenements.filter((e) => e.nature === 'mission').length, dates(1).length);
    assert.ok(ag.evenements.every((e) => !e.conflit));
  });
  test('chevauchement partiel : refusé, sans dire où ni avec qui ; bout à bout accepté', async () => {
    const { filId } = await discuter({}, 'agentC', 'c');
    const e = await proposer('agentC', filId, mardi('15:00', '17:00')).catch((x) => x);
    assert.equal(e.cle, 'indisponible');
    assert.doesNotMatch(e.message, /Université|Routage|mission/i);
    await refuse(proposer('reseaux', filId, mardi('17:30', '19:00')), 'conflit-agenda');
    await proposer('agentC', filId, mardi('14:00', '16:00'));
  });
  test('deux confirmations simultanées : une seule réservation', async () => {
    const [x, y] = await Promise.all([discuter(), discuter({}, 'agentC', 'c')]);
    const jeudi = (debut, fin) => [{ jour: 3, debut, fin }];
    const [p, q] = await Promise.all([proposer('agentB', x.filId, jeudi('10:00', '12:00')), proposer('agentC', y.filId, jeudi('11:00', '13:00'))]);
    const s = await Promise.allSettled([
      appel('reseaux', 'fil.confirmer', { filId: x.filId, propositionId: p.id, accepter: true }), appel('reseaux', 'fil.confirmer', { filId: y.filId, propositionId: q.id, accepter: true }),
    ]);
    assert.deepEqual(s.map((k) => k.status).sort(), ['fulfilled', 'rejected']);
    assert.equal(s.find((k) => k.status === 'rejected').reason.cle, 'conflit-agenda');
    assert.equal(await compter('engagements', where('filId', 'in', [x.filId, y.filId])), 1);
  });
  test('cours, jour férié, examen et trajet', async () => {
    const [v1, v2, v3] = dates(4);
    await b.ecrire('institutions/a/matieres/m1', { nom: 'Réseaux', enseignantId: 'reseaux', promoId: 'RSS_L2' });
    await b.ecrire('institutions/a/edt/RSS_L2', { estActuelle: true, creneaux: [{ jour: 4, heure: '08:00', fin: '10:00', matiereId: 'm1', matiere: 'Réseaux', salle: 'A1', id: 's1' }] });
    const { filId } = await discuter();
    const une = (date, debut, fin, plus) => proposer('agentB', filId, [{ date, debut, fin }], plus);
    await refuse(une(v1, '09:00', '11:00'), 'indisponible');
    await une(v1, '10:00', '12:00');
    // Férié chez A : le cours n'a pas lieu, la personne est libre.
    const a = await b.lire('institutions/a');
    await b.ecrire('institutions/a', { ...a, calendrier: { ...a.calendrier, feries: [{ date: v2, libelle: 'Férié' }] } });
    await une(v2, '09:00', '11:00');
    await refuse(une(v3, '09:00', '11:00'), 'indisponible');
    // Un trajet d'une heure entre deux universités ; aucun à distance.
    await appel('reseaux', 'reseau.profil', { disciplines: ['info.reseaux'], alertes: true, trajetMinutes: 60 });
    await refuse(une(v1, '10:30', '12:00'), 'indisponible');
    await une(v1, '11:00', '12:00');
    await une(v1, '10:00', '12:00', { modalite: 'distance' });
    await b.ecrire('institutions/c/examens/e1', { surveillantId: 'reseaux', matiere: 'Partiel', salle: 'C1', debut: new Date(`${v2}T14:00:00Z`), fin: new Date(`${v2}T16:00:00Z`), visible: true });
    await refuse(une(v2, '15:00', '17:00'), 'indisponible');
    await une(v2, '17:00', '18:00');
    await appel('reseaux', 'reseau.profil', { disciplines: ['info.reseaux'], alertes: true, trajetMinutes: 0 });
  });
  test('exception de récurrence et fuseau différent', async () => {
    const [m1, m2] = dates(1);
    const { filId } = await discuter();
    // Le mardi de 16 h à 18 h est pris ; une date exclue ne gêne pas l'autre.
    await refuse(proposer('agentB', filId, [{ date: m1, debut: '16:00', fin: '18:00' }]), 'indisponible');
    await refuse(proposer('agentB', filId, mardi('17:00', '18:00'), { exceptions: [m1, m2] }), 'indisponible');
    await proposer('agentB', filId, mardi('17:00', '18:00'), { exceptions: dates(1).slice(1), du: jour(1), au: DU <= m1 ? jour(6) : AU }).catch((e) => assert.ok(['creneaux', 'indisponible'].includes(e.cle)));
    const c = await b.lire('institutions/c');
    await b.ecrire('institutions/c', { ...c, calendrier: { ...c.calendrier, fuseau: 'Africa/Kinshasa' } });
    const y = await discuter({}, 'agentC', 'c');
    // 17 h à Kinshasa est 16 h à Nouakchott : occupé. 15 h – 17 h : libre.
    await refuse(proposer('agentC', y.filId, [{ date: m1, debut: '17:00', fin: '18:00' }]), 'indisponible');
    await proposer('agentC', y.filId, [{ date: m1, debut: '15:00', fin: '17:00' }]);
    await b.ecrire('institutions/c', c);
  });
  test('remplacement pourvu : l\'offre se ferme ; annulation, remise en vente et heures', async () => {
    const [s1] = dates(5);
    const { o, filId } = await discuter({ type: 'remplacement', reponseHeures: 24, plages: [{ date: s1, debut: '08:00', fin: '10:00' }] });
    const limite = (await b.lire(`${R}/offres/${o}`)).limite.toDate();
    assert.ok(limite.getTime() - Date.now() < 24.1 * 3_600_000, 'délai de réponse appliqué');
    const p = await proposer('reseaux', filId, [{ date: s1, debut: '08:00', fin: '10:00' }]);
    await appel('agentB', 'fil.confirmer', { filId, propositionId: p.id, accepter: true });
    assert.equal((await b.lire(`${R}/offres/${o}`)).statut, 'pourvue');
    await refuse(appel('reseaux', 'engagement.heures', { id: p.id, date: s1, minutes: 120 }), 'seance-avenir');
    await b.ecrire('plateforme/v1/demo/horloge', { decalageJours: 40 });
    await appel('reseaux', 'engagement.heures', { id: p.id, date: s1, minutes: 120 });
    await refuse(appel('reseaux', 'engagement.heures.valider', { id: p.id, date: s1 }), 'etat');
    await refuse(appel('agentB', 'engagement.heures.valider', { id: p.id, date: s1, minutes: 90 }), 'motif');
    await appel('agentB', 'engagement.heures.valider', { id: p.id, date: s1, minutes: 90, motif: 'Départ avancé' });
    await refuse(appel('reseaux', 'engagement.heures', { id: p.id, date: s1, minutes: 120 }), 'heures-validees');
    const h = await appel('agentB', 'recrutement.heures', { mois: s1.slice(0, 7) });
    assert.deepEqual([h.minutesValidees, h.lignes[0].corrections[0].minutes], [90, 120]);
    assert.equal((await appel('agentC', 'recrutement.heures', { mois: s1.slice(0, 7) }, 'c')).lignes.length, 0);
    await b.ecrire('plateforme/v1/demo/horloge', { decalageJours: 0 });
    await appel('agentB', 'engagement.annuler', { id: p.id, motif: 'Cours déplacé' });
    assert.equal((await b.lire(`${R}/engagements/${p.id}`)).libere, false);
    await appel('reseaux', 'engagement.liberer', { id: p.id });
    assert.equal((await b.lire(`${R}/engagements/${p.id}`)).libere, true);
    const rp = await appel('agentB', 'recrutement.remplacer', { id: p.id });
    assert.deepEqual([(await b.lire(`${R}/offres/${rp.offreId}`)).statut, (await b.lire(`${R}/offres/${rp.offreId}`)).type], ['brouillon', 'remplacement']);
  });
  test('vacataire : validé par l\'administration, accepté par l\'enseignant, limité dans le temps', async () => {
    const e = (await getDocs(query(collection(b.base, `${R}/engagements`), where('institutionId', '==', 'b'), where('statut', '==', 'confirme')))).docs[0];
    assert.equal(await b.lire('institutions/b/members/reseaux'), undefined);
    await refuse(appel('agentB', 'recrutement.vacataire', { id: e.id, accepter: true }), 'interdit');
    await refuse(appel('reseaux', 'engagement.rejoindre', { id: e.id }), 'rattachement');
    await appel('adminB', 'recrutement.vacataire', { id: e.id, accepter: true });
    await appel('reseaux', 'engagement.rejoindre', { id: e.id });
    const m = await b.lire('institutions/b/members/reseaux');
    assert.deepEqual([m.roles, m.droits, m.statut], [['enseignant'], [], 'actif']);
    assert.ok(m.accesAu.toDate() > new Date(AU) && m.accesAu.toDate() < new Date(Date.parse(AU) + 16 * 86_400_000));
    await assertFails(getDocs(collection(b.F('reseaux'), 'institutions/b/inscriptions')));
  });
  test('tableau de bord et console : des totaux, aucun nom', async () => {
    const t = await appel('agentB', 'recrutement.bord');
    assert.ok(t.nonCouvertes > 0 && t.candidaturesEnAttente > 0);
    assert.doesNotMatch(JSON.stringify(t), /reseaux|Test/);
    await refuse(appel('sansDroit', 'recrutement.bord'), 'interdit');
    await refuse(appel('adminB', 'plateforme.reseau'), 'interdit');
  });
});

describe('Départs et fermeture', () => {
  test('dernière université quittée : annonces suspendues, plus aucun accès', async () => {
    const id = await publierDispo('compta', { disciplines: ['gestion.compta'] });
    await attendre(async () => b.lire(`${R}/equipes/b/disponibilites/${id}`), 'fiche');
    await b.membre('a', 'compta', ['enseignant'], { statut: 'suspendu' });
    await attendre(async () => (await b.lire(`${R}/disponibilites/${id}`)).statut === 'pause', 'pause');
    await attendre(async () => !(await b.lire(`${R}/equipes/b/disponibilites/${id}`)), 'fiche retirée');
    await refuse(appel('compta', 'disponibilite.statut', { id, statut: 'publiee' }), 'affiliation');
    await assertFails(getDocs(query(collection(b.F('compta'), `${R}/offres`), where('statut', '==', 'publiee'))));
    // Se retirer reste toujours possible.
    await appel('compta', 'disponibilite.statut', { id, statut: 'retiree' });
  });
  test('quitter une université sur deux ne change rien', async () => {
    await b.membre('c', 'reseaux', ['enseignant'], { statut: 'suspendu' });
    await calme();
    assert.equal((await b.lire(`${R}/profils/reseaux`)).verifie, true);
  });
  test('module coupé par l\'établissement ou la plateforme : plus rien, sans casser le reste', async () => {
    await refuse(appel('agentB', 'parametres.recrutement', { actif: false }), 'interdit');
    await appel('adminB', 'parametres.recrutement', { actif: false });
    await refuse(appel('agentB', 'recrutement.offre', offre()), 'recrutement-ferme');
    await assertFails(getDocs(query(collection(b.F('agentB'), `${R}/offres`), where('institutionId', '==', 'b'))));
    await appel('adminB', 'parametres.recrutement', { actif: true });
    await b.ecrire(`${R}/parametres/config`, { actif: false });
    await refuse(appel('reseaux', 'reseau.ouvrir'), 'reseau-ferme');
    assert.equal((await appel('reseaux', 'reseau.etat')).actif, false);
    await b.ecrire(`${R}/parametres/config`, { actif: true });
  });
  test('aide : diagnostic envoyé seulement avec accord, identifiants masqués', async () => {
    const x = { message: 'Écran vide', parcours: 'messages', version: '1.0', plateforme: 'web', ecran: '/opportunites/fil/abcdefghijklmnopqrstuvwxyz' };
    const c1 = cle(), c2 = cle();
    await appel('reseaux', 'aide.demander', { ...x, cle: c1, consentement: false });
    await appel('reseaux', 'aide.demander', { ...x, cle: c2, consentement: true, reference: 'UT-ABCD2345' });
    assert.equal((await b.lire(`${R}/assistance/reseaux_${c1}`)).diagnostic, null);
    assert.equal((await b.lire(`${R}/assistance/reseaux_${c2}`)).diagnostic.ecran, '/opportunites/fil/…');
  });
  test('réponse de l\'assistance : la personne est prévenue, une seule fois', async () => {
    const c = cle(), id = `reseaux_${c}`;
    await appel('reseaux', 'aide.demander', { message: 'Page vide', parcours: 'autre', cle: c, consentement: false });
    await refuse(appel('agentB', 'plateforme.aide.repondre', { id, reponse: 'Bonjour' }), 'interdit');
    await b.o.compte('soutien', { telephone: '+22220000008' });
    b.jetons.soutien = await b.o.connecter('soutien@unitrack.test');
    await b.ecrire('plateforme/v1/equipe/soutien', { email: 'soutien@unitrack.test', actif: true, permissions: ['assistance'] });
    for (let i = 0; i < 2; i++) await appel('soutien', 'plateforme.aide.repondre', { id, reponse: 'Corrigé.' });
    await attendre(async () => (await avis('reseaux', 'aide')).length > 0, 'réponse');
    await calme();
    assert.equal((await avis('reseaux', 'aide')).length, 1);
    assert.equal((await b.lire(`${R}/assistance/${id}`)).statut, 'traite');
  });
  test('un CV stocké n\'a aucun accès direct, même pour son auteur', async () => {
    const chemin = 'reseau/cv/reseaux/essai.pdf';
    for (const uid of ['reseaux', 'agentB', 'adminB']) {
      const fichier = ref(b.env.authenticatedContext(uid).storage(), chemin);
      await assertFails(uploadBytes(fichier, new Uint8Array(4)));
      await assertFails(getBytes(fichier));
    }
  });
});
