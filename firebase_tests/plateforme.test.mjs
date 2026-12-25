// Deux universités fictives, de la demande commerciale à l'expiration. Les
// appels passent par les vraies fonctions, règles et authentification locales.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { after, before, describe, test } from 'node:test';
import { assertFails as refuse, assertSucceeds as accepte, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, collectionGroup, disableNetwork, doc, enableNetwork, getCountFromServer, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where,
} from 'firebase/firestore';
import { getDownloadURL, ref, uploadBytes } from 'firebase/storage';
import { outils } from './outils.mjs';

const PROJET = 'demo-unitrack';
const o = outils(PROJET);
const lire = (f) => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8');
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64').toString('base64');
let env, admin, pdg, finAdmin;
const jetons = {};
const cle = (attendue) => (e) => { assert.equal(e.cle, attendue, e.message); return true; };
const refusServeur = (p, attendue) => assert.rejects(p, cle(attendue));
const session = (uid, secondFacteur = false) => env.authenticatedContext(uid, {
  email: mail(uid), firebase: { sign_in_provider: 'password', ...(secondFacteur ? { sign_in_second_factor: 'phone' } : {}) },
});
const F = (uid, mfa) => session(uid, mfa).firestore();
const lireDoc = async (chemin) => (await getDoc(doc(admin, chemin))).data();
const liste = async (c, ...f) => (await getDocs(query(collection(admin, c), ...f))).docs.map((d) => ({ id: d.id, ...d.data() }));
const dernierCourriel = async (a, sujet) => (await liste('plateforme/v1/courriels', where('a', '==', a)))
  .filter((c) => c.sujet.includes(sujet)).sort((x, y) => y.creeLe - x.creeLe)[0];
const P = 'plateforme/v1';
const mail = (uid) => `${uid}@unitrack.test`.toLowerCase();

async function creerCompte(uid) {
  await o.compte(uid);
  jetons[uid] = await o.connecter(mail(uid));
  await setDoc(doc(admin, `users/${uid}`), { prenom: uid, nom: 'Test', email: mail(uid), createdAt: Timestamp.now() });
  return jetons[uid];
}

/** Demande, confirmation du contact, devis, acceptation : jusqu'à la facture. */
async function commander(nom, contact, options = {}) {
  const email = mail(contact);
  const d = await o.appeler(null, 'public.demande', { offreId: options.offre ?? 'pro', etablissement: nom, contact: 'Direction', email, pays: 'Mauritanie', etudiants: options.etudiants ?? 300, campus: 1 });
  await refusServeur(o.appeler(pdg, 'devis.creer', { demandeId: d.demandeId, offreId: 'pro' }), 'contact');
  const { code } = await dernierCourriel(email, 'Confirmez');
  await refusServeur(o.appeler(null, 'public.confirmer', { ...d, code: '000000' }), 'code');
  await o.appeler(null, 'public.confirmer', { ...d, code });
  const devis = await o.appeler(pdg, 'devis.creer', { demandeId: d.demandeId, offreId: options.offre ?? 'pro', ...options.devis });
  const r = await o.appeler(null, 'public.devis', { ...d, devisId: devis.devisId, accepte: true, conditionsAcceptees: true, signataire: 'Direction' });
  return { ...d, ...devis, ...r, email };
}
const declarer = (c, montant, reference, plus = {}) => o.appeler(null, 'public.paiement', {
  demandeId: c.demandeId, suivi: c.suivi, factureId: c.factureId, montant, devise: 'MRU', reference, justificatif: { base64: PNG }, ...plus,
});
const valider = (paiementId, montant) => o.appeler(pdg, 'paiement.valider', { paiementId, montant });
const inviterEtAccepter = async (institutionId, uid, roles, plus = {}) => {
  await creerCompte(uid);
  await o.appeler(jetons.adminA, 'membre.inviter', { institutionId, email: mail(uid), roles, ...plus });
  const lien = (await dernierCourriel(mail(uid), 'accès')).lien.split('/').pop();
  await o.appeler(jetons[uid], 'adhesion.accepter', { jeton: lien });
};

let A, B, instA, instB;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJET, firestore: { rules: lire('firestore.rules') }, storage: { rules: lire('storage.rules') },
  });
  await o.vider();
  // Le client sans règles est fermé à la fin de cette fonction : elle dure
  // autant que la suite.
  await new Promise((pret) => {
    env.withSecurityRulesDisabled((ctx) => { admin = ctx.firestore(); pret(); return new Promise((r) => { finAdmin = r; }); });
  });
  await o.compte('pdg');
  const script = (...a) => execFileSync('node', ['scripts/proprietaire.mjs', '--projet', PROJET, '--uid', 'pdg', ...a], {
    cwd: new URL('../functions/', import.meta.url), encoding: 'utf8',
    env: { ...process.env },
  });
  assert.match(script(), /Simulation/);
  assert.match(script('--telephone', '+22220000001'), /Simulation/);
  assert.equal(await lireDoc(`${P}/equipe/pdg`), undefined, 'la simulation n\'écrit rien');
  script('--telephone', '+22220000001', '--appliquer');
  assert.throws(() => script('--telephone', '+22220000002', '--appliquer'), 'un second facteur existant ne se remplace pas');
  pdg = await o.connecter('pdg@unitrack.test');
});
after(async () => {
  if (process.env.FIGER) await figer(process.env.FIGER);
  finAdmin?.();
  await env.cleanup();
});

describe('Console du propriétaire', () => {
  test('chaque action privilégiée refuse un inconnu et un simple connecté', async () => {
    const { ACTIONS } = await import('../functions/lib/index.js').then((m) => m.default ?? m);
    await creerCompte('intrus');
    const privees = Object.entries(ACTIONS).filter(([, a]) => a.acces !== 'public');
    assert.ok(privees.length > 50);
    for (const [nom, a] of privees) {
      await refusServeur(o.appeler(null, nom, { institutionId: 'x' }), 'connexion');
      if (a.acces !== 'connecte') await refusServeur(o.appeler(jetons.intrus, nom, { institutionId: 'x' }), 'interdit');
    }
  });

  test('second facteur exigé, par le serveur et par les règles', async () => {
    await o.compte('assistant');
    await setDoc(doc(admin, `${P}/equipe/assistant`), { email: 'assistant@unitrack.test', actif: true, permissions: ['facturation'] });
    await refusServeur(o.appeler(await o.connecter('assistant@unitrack.test'), 'plateforme.indicateurs'), 'second-facteur');
    await refuse(getDocs(collection(F('assistant'), `${P}/factures`)));
    await accepte(getDocs(collection(F('assistant', true), `${P}/factures`)));
    // Délégation limitée : la facturation ne donne pas le journal.
    await refuse(getDocs(collection(F('assistant', true), `${P}/journal`)));
    await refuse(setDoc(doc(F('pdg', true), `${P}/equipe/intrus`), { actif: true, permissions: ['proprietaire'] }));
    await refuse(setDoc(doc(F('pdg', true), `${P}/journal/x`), { action: 'faux' }));
  });

  test('offre versionnée, et aucun prix dans la page publique', async () => {
    const offre = {
      offreId: 'pro', nom: 'Pro', modules: ['finances', 'rapports'], campusMax: 1, devise: 'MRU', dureeMois: 12, graceJours: 10, retard: 'lectureSeule',
      tranches: [{ jusqua: 500, prix: 12_000_000 }, { jusqua: null, prix: null }], essaiJours: 30,
    };
    assert.equal((await o.appeler(pdg, 'offre.enregistrer', offre)).version, 1);
    assert.equal((await o.appeler(pdg, 'offre.enregistrer', { ...offre, description: 'v2' })).version, 2);
    assert.equal((await lireDoc(`${P}/offres/pro/versions/1`)).description, '');
    await refusServeur(o.appeler(pdg, 'offre.enregistrer', { ...offre, tranches: [{ jusqua: 10, prix: 10.5 }] }), 'montant');
    const publiques = await o.appeler(null, 'public.offres');
    assert.equal(publiques.offres.length, 1);
    assert.doesNotMatch(JSON.stringify(publiques), /prix|tarif|12000000|tranche/i);
  });
});

describe('Scénario 1 : de la demande à l\'espace', () => {
  test('devis, facture, paiement partiel, solde, activation unique', async () => {
    A = await commander('Université Fictive A', 'directionA');
    const f = await lireDoc(`${P}/factures/${A.factureId}`);
    assert.deepEqual([f.total, f.solde, f.statut, f.devise], [12_000_000, 12_000_000, 'emise', 'MRU']);
    assert.match(f.numero, /^F-\d{4}-00001$/);
    // Le tarif change ensuite : devis, contrat et facture gardent le leur.
    await o.appeler(pdg, 'offre.enregistrer', { offreId: 'pro', nom: 'Pro', modules: ['finances', 'rapports'], devise: 'MRU', dureeMois: 12, graceJours: 10, retard: 'lectureSeule', tranches: [{ jusqua: null, prix: 99_000_000 }] });
    assert.equal((await lireDoc(`${P}/contrats/${A.contratId}`)).montant, 12_000_000);

    const p1 = await declarer(A, 5_000_000, 'VIR 001');
    assert.equal((await liste('institutions')).length, 0, 'un justificatif seul n\'active rien');
    await refusServeur(valider(p1.paiementId, 4_999_999), 'rapprochement');
    assert.deepEqual((({ statut, active }) => [statut, active])(await valider(p1.paiementId, 5_000_000)), ['partielle', false]);
    const p2 = await declarer(A, 7_000_000, 'VIR 002');
    // Deux validations au même instant : un seul encaissement, un seul espace.
    const r = await Promise.allSettled([valider(p2.paiementId, 7_000_000), valider(p2.paiementId, 7_000_000), valider(p2.paiementId, 7_000_000)]);
    assert.equal(r.filter((x) => x.status === 'fulfilled' && x.value.active).length, 1);
    const apres = await lireDoc(`${P}/factures/${A.factureId}`);
    assert.deepEqual([apres.paye, apres.solde, apres.statut], [12_000_000, 0, 'payee']);
    const etabs = await liste('institutions');
    assert.equal(etabs.length, 1);
    instA = etabs[0].id;
    assert.equal(etabs[0].acces, 'complet');
    assert.equal(etabs[0].calendrier.fuseau, 'Africa/Nouakchott');
    assert.equal(etabs[0].fraisActifs, false, 'frais de scolarité éteints par défaut');
    assert.equal((await liste(`${P}/invitations`)).length, 1);
  });

  test('le responsable accepte ; un autre compte ne peut pas', async () => {
    const lien = (await dernierCourriel('directiona@unitrack.test', 'accès')).lien.split('/').pop();
    await refusServeur(o.appeler(jetons.intrus, 'adhesion.accepter', { jeton: lien }), 'invitation-autre');
    await creerCompte('directionA');
    jetons.adminA = jetons.directionA;
    assert.equal((await o.appeler(jetons.adminA, 'adhesion.accepter', { jeton: lien })).institutionId, instA);
    assert.deepEqual((await lireDoc(`institutions/${instA}/members/directionA`)).roles, ['administrateur']);
    await creerCompte('voleur');
    await refusServeur(o.appeler(jetons.voleur, 'adhesion.accepter', { jeton: lien }), 'invitation');
  });

  test('établissement public : bon de commande validé avant paiement', async () => {
    B = await commander('Université Fictive B', 'directionB', { devis: { demarrage: 'bonCommande', retard: 'continuite', depassementAutorise: false } });
    const envoyer = () => o.appeler(null, 'public.bon', { demandeId: B.demandeId, suivi: B.suivi, contratId: B.contratId, numero: 'BC-77', date: '2026-10-01', fichier: { base64: PNG } });
    await envoyer();
    assert.equal((await liste('institutions')).length, 1, 'transmettre un bon n\'active rien');
    await o.appeler(pdg, 'bon.traiter', { contratId: B.contratId, accepte: false, motif: 'Signature manquante' });
    await envoyer();
    assert.equal((await o.appeler(pdg, 'bon.traiter', { contratId: B.contratId, accepte: true })).active, true);
    const c = await lireDoc(`${P}/contrats/${B.contratId}`);
    instB = c.institutionId;
    const fin = c.fin.toMillis();
    const f = await lireDoc(`${P}/factures/${B.factureId}`);
    assert.deepEqual([f.statut, f.paye, f.bonCommande], ['emise', 0, 'BC-77'], 'un bon n\'est pas un encaissement');
    // Payée plus tard : la facture est soldée, la période n'est pas doublée.
    const p = await declarer(B, 99_000_000, 'VIR B1');
    await valider(p.paiementId, 99_000_000);
    assert.equal((await lireDoc(`${P}/contrats/${B.contratId}`)).fin.toMillis(), fin);
    const lien = (await dernierCourriel('directionb@unitrack.test', 'accès')).lien.split('/').pop();
    await creerCompte('directionB');
    await o.appeler(jetons.directionB, 'adhesion.accepter', { jeton: lien });
  });
});

describe('Scénario 2 : promotion, classe, dépôt, correction', () => {
  let classeA, code, matA;
  test('formations, import avec aperçu, quota et rapport d\'erreurs', async () => {
    for (const [j, i] of [[jetons.directionA, instA], [jetons.directionB, instB]]) {
      await o.appeler(j, 'filiere.enregistrer', { institutionId: i, code: 'RSS', nom: 'Réseaux', niveaux: ['L2', 'L3'] });
    }
    const lignes = [
      { prenom: 'Sara', nom: 'Fictive', email: 'sara@unitrack.test', filiere: 'RSS', niveau: 'L2', matricule: 'M1' },
      { prenom: 'Karim', nom: 'Fictif', email: 'karim@unitrack.test', filiere: 'RSS', niveau: 'L2' },
      { prenom: 'X', nom: 'Y', email: 'pas-un-email', filiere: 'RSS', niveau: 'L2' },
      { prenom: 'X', nom: 'Y', email: 'x@unitrack.test', filiere: 'INCONNUE', niveau: 'L2' },
      { prenom: 'Double', nom: 'Fictif', email: 'sara@unitrack.test', filiere: 'RSS', niveau: 'L2' },
    ];
    const apercu = await o.appeler(jetons.adminA, 'etudiants.importer', { institutionId: instA, lignes });
    assert.deepEqual([apercu.valides, apercu.importes, apercu.erreurs.map((e) => e.ligne)], [2, 0, [4, 5, 6]]);
    assert.equal((await liste(`institutions/${instA}/inscriptions`)).length, 0);
    assert.equal((await o.appeler(jetons.adminA, 'etudiants.importer', { institutionId: instA, lignes, simulation: false })).importes, 2);
    // Rejouer le même fichier n'inscrit personne deux fois.
    assert.equal((await o.appeler(jetons.adminA, 'etudiants.importer', { institutionId: instA, lignes, simulation: false })).importes, 0);
    assert.equal((await lireDoc(`institutions/${instA}/compteurs/effectifs`)).etudiants, 2);
    await updateDoc(doc(admin, `institutions/${instA}`), { 'quotas.etudiants': 2 });
    await refusServeur(o.appeler(jetons.adminA, 'etudiants.importer', { institutionId: instA, simulation: false, lignes: [{ ...lignes[0], email: 'autre@unitrack.test', matricule: 'M9' }] }), 'quota-etudiants');
    await updateDoc(doc(admin, `institutions/${instA}`), { 'quotas.etudiants': 300 });
    for (const uid of ['sara', 'karim']) {
      await creerCompte(uid);
      const lien = (await dernierCourriel(mail(uid), 'accès')).lien.split('/').pop();
      await o.appeler(jetons[uid], 'adhesion.accepter', { jeton: lien });
    }
    const sara = await lireDoc(`institutions/${instA}/members/sara`);
    assert.deepEqual([sara.matricule, sara.promoId, sara.cibles], ['M1', 'RSS_L2', ['RSS_L2']]);
  });

  test('classe par code : conditions vérifiées, aucun droit d\'administration', async () => {
    await inviterEtAccepter(instA, 'prof', ['enseignant']);
    await inviterEtAccepter(instA, 'scolA', ['scolarite']);
    // Même matière et mêmes codes dans B, avec le même enseignant.
    await o.appeler(jetons.directionB, 'membre.inviter', { institutionId: instB, email: 'prof@unitrack.test', roles: ['enseignant'] });
    await o.appeler(jetons.prof, 'adhesion.accepter', { jeton: (await dernierCourriel('prof@unitrack.test', 'Université Fictive B')).lien.split('/').pop() });
    const matiere = { nom: 'Algorithmique', enseignantId: 'prof', enseignantNom: 'prof Test', promoId: 'RSS_L2', moduleId: 'm', semestre: 'S1', credits: 4, coefficient: 2, aTP: true, statut: 'active' };
    matA = doc(F('scolA'), `institutions/${instA}/matieres/algo`);
    await accepte(setDoc(matA, matiere));
    await refuse(setDoc(doc(F('scolA'), `institutions/${instB}/matieres/algo`), matiere));
    await setDoc(doc(admin, `institutions/${instB}/matieres/algo`), { ...matiere, coefficient: 5 });

    classeA = (await o.appeler(jetons.prof, 'classe.creer', { institutionId: instA, nom: 'Algo L2', matiereId: 'algo', approbation: false })).classeId;
    ({ code } = await o.appeler(jetons.prof, 'classe.code', { institutionId: instA, classeId: classeA, operation: 'renouveler' }));
    await refuse(getDoc(doc(F('sara'), `institutions/${instA}/classes/${classeA}/prive/invitation`)));
    assert.equal((await o.appeler(jetons.sara, 'classe.rejoindre', { institutionId: instA, code: ` ${code.toLowerCase()} ` })).statut, 'actif');
    await o.appeler(jetons.sara, 'classe.rejoindre', { institutionId: instA, code });
    assert.equal((await lireDoc(`institutions/${instA}/classes/${classeA}`)).participants, 1, 'rejoindre deux fois compte une fois');
    const sara = await lireDoc(`institutions/${instA}/members/sara`);
    assert.deepEqual([sara.roles, sara.cibles], [['etudiant'], ['RSS_L2', `classe_${classeA}`]]);
    await refusServeur(o.appeler(jetons.sara, 'classe.code', { institutionId: instA, classeId: classeA, operation: 'renouveler' }), 'interdit');
    // Le code de A ne vaut rien dans B.
    await o.appeler(jetons.directionB, 'etudiants.importer', { institutionId: instB, simulation: false, lignes: [{ prenom: 'Lina', nom: 'B', email: 'lina@unitrack.test', filiere: 'RSS', niveau: 'L2' }] });
    await creerCompte('lina');
    await o.appeler(jetons.lina, 'adhesion.accepter', { jeton: (await dernierCourriel('lina@unitrack.test', 'accès')).lien.split('/').pop() });
    await refusServeur(o.appeler(jetons.lina, 'classe.rejoindre', { institutionId: instB, code }), 'code-classe');
    await refusServeur(o.appeler(jetons.lina, 'classe.rejoindre', { institutionId: instA, code }), 'interdit');
    await o.appeler(jetons.prof, 'classe.code', { institutionId: instA, classeId: classeA, operation: 'revoquer' });
    await refusServeur(o.appeler(jetons.karim, 'classe.rejoindre', { institutionId: instA, code }), 'code-classe');
  });

  test('devoir de classe, dépôt, retour, correction, report sans double compte', async () => {
    const I = `institutions/${instA}`;
    const devoir = { matiereId: 'algo', enseignantId: 'prof', classeId: classeA, cible: `classe_${classeA}`, promoId: 'RSS_L2', titre: 'TP 1', consigne: 'Trier', deadline: Timestamp.fromMillis(Date.now() + 1e8), typeNote: 'tp', createdAt: Timestamp.now() };
    await accepte(setDoc(doc(F('prof'), `${I}/devoirs/tp1`), devoir));
    await refuse(setDoc(doc(F('prof'), `${I}/devoirs/faux`), { ...devoir, cible: 'RSS_L3' }));
    const lireDevoirs = (uid) => getDocs(query(collection(F(uid), `${I}/devoirs`), where('cible', 'in', ['RSS_L2', `classe_${classeA}`])));
    assert.equal((await lireDevoirs('sara')).size, 1);
    await refuse(lireDevoirs('karim')); // pas dans la classe
    const rendu = { devoirId: 'tp1', etudiantId: 'sara', enseignantId: 'prof', matiereId: 'algo', etudiantNom: 'sara Test', devoirTitre: 'TP 1', texte: 'v1', statut: 'rendu', rendusAt: serverTimestamp(), horodatage: 'serveur' };
    const s = doc(F('sara'), `${I}/rendus/tp1_sara`), p = doc(F('prof'), `${I}/rendus/tp1_sara`);
    await accepte(setDoc(s, rendu));
    await refuse(setDoc(doc(F('karim'), `${I}/rendus/tp1_karim`), { ...rendu, etudiantId: 'karim', etudiantNom: 'karim Test' }));
    await accepte(setDoc(doc(F('prof'), `${I}/rendus/tp1_sara/prive/brouillon`), { note: 9 }));
    await refuse(getDoc(doc(F('sara'), `${I}/rendus/tp1_sara/prive/brouillon`)));
    await accepte(updateDoc(p, { statut: 'aReprendre', feedback: 'Précisez la complexité' }));
    const v1 = (await getDoc(s)).data();
    await accepte(setDoc(doc(F('sara'), `${I}/rendus/tp1_sara/versions/1`), { texte: v1.texte, rendusAt: v1.rendusAt }));
    await accepte(setDoc(s, { ...rendu, texte: 'v2' }));
    await accepte(updateDoc(p, { statut: 'corrige', note: 16, feedback: 'Bien', corrigeAt: Timestamp.now() }));
    await refuse(updateDoc(s, { texte: 'après correction' }));
    const reporter = (simulation) => o.appeler(jetons.prof, 'carnet.reporter', { institutionId: instA, matiereId: 'algo', champ: 'tp', devoirs: ['tp1'], simulation });
    assert.equal((await reporter(true)).reportes, 1);
    assert.equal((await liste(`${I}/notes`)).length, 0);
    await reporter(false);
    await reporter(false);
    const [n, ...autres] = await liste(`${I}/notes`);
    assert.deepEqual([n.tp, autres.length], [16, 0]);
    assert.equal((await liste(`institutions/${instB}/notes`)).length, 0);
  });

  test('versions d\'une copie : exactes, lisibles par les deux, jamais réécrites', async () => {
    const R = `institutions/${instA}/rendus/tp1_sara`;
    const v = doc(F('sara'), `${R}/versions/1`);
    await accepte(getDoc(v));
    await accepte(getDoc(doc(F('prof'), `${R}/versions/1`)));
    await refuse(getDoc(doc(F('karim'), `${R}/versions/1`)));
    await refuse(updateDoc(v, { texte: 'autre' }));
    // Une version qui ne reprend pas la copie en place est refusée.
    await refuse(setDoc(doc(F('sara'), `${R}/versions/faux`), { texte: 'inventé', rendusAt: Timestamp.fromMillis(1) }));
  });

  test('QCM : le corrigé reste au serveur, une seule tentative', async () => {
    const I = `institutions/${instA}`;
    const qcm = {
      institutionId: instA, classeId: classeA, cle: 'qcm1', titre: 'Contrôle', consigne: '', chapitre: 'Tris', typeNote: 'td',
      deadline: new Date(Date.now() + 1e8).toISOString(),
      questions: [{ enonce: '1 + 1', choix: ['1', '2'], bonne: 1 }, { enonce: 'Pair ?', choix: ['3', '4', '5'], bonne: 1 }],
    };
    await refusServeur(o.appeler(jetons.sara, 'qcm.creer', qcm), 'interdit');
    await refusServeur(o.appeler(jetons.prof, 'qcm.creer', { ...qcm, questions: [{ enonce: 'x', choix: ['a', 'a'], bonne: 0 }] }), 'qcm');
    const { devoirId } = await o.appeler(jetons.prof, 'qcm.creer', qcm);
    assert.equal((await o.appeler(jetons.prof, 'qcm.creer', qcm)).devoirId, devoirId, 'renvoyer la même création ne la double pas');
    const vu = (await getDoc(doc(F('sara'), `${I}/devoirs/${devoirId}`))).data();
    assert.ok(!JSON.stringify(vu).includes('bonne'), 'aucune bonne réponse dans le document lisible');
    await refuse(getDoc(doc(F('sara'), `${I}/devoirs/${devoirId}/prive/corrige`)));
    await accepte(getDoc(doc(F('prof'), `${I}/devoirs/${devoirId}/prive/corrige`)));
    // Ni un enseignant ni un étudiant ne contourne le serveur.
    await refuse(setDoc(doc(F('prof'), `${I}/devoirs/libre`), { ...vu, type: 'qcm' }));
    await refuse(setDoc(doc(F('sara'), `${I}/rendus/${devoirId}_sara`), { devoirId, etudiantId: 'sara', enseignantId: 'prof', matiereId: 'algo', etudiantNom: 'sara Test', devoirTitre: 'Contrôle', texte: 'x', statut: 'rendu', rendusAt: serverTimestamp(), horodatage: 'serveur' }));
    const repondre = (uid, reponses) => o.appeler(jetons[uid], 'qcm.repondre', { institutionId: instA, devoirId, reponses });
    await refusServeur(repondre('karim', [1, 1]), 'interdit');
    await refusServeur(repondre('sara', [1]), 'qcm');
    const [a, b] = await Promise.all([repondre('sara', [1, 0]), repondre('sara', [1, 0])]);
    // L'un des deux envois est arrivé premier ; l'autre reçoit la même note.
    assert.deepEqual([a.note, b.note, a.justes ?? b.justes], [10, 10, 1]);
    const encore = await repondre('sara', [1, 1]);
    assert.deepEqual([encore.note, encore.dejaRendu, encore.bonnes], [10, true, []], 'pas de corrigé avant l\'échéance');
    await updateDoc(doc(admin, `${I}/devoirs/${devoirId}`), { deadline: Timestamp.fromMillis(Date.now() - 1000) });
    assert.deepEqual((await repondre('sara', [])).bonnes, [1, 1]);
    await updateDoc(doc(admin, `${I}/devoirs/${devoirId}`), { deadline: Timestamp.fromMillis(Date.now() + 1e8) });
  });

  test('participants par lot : tout ou rien, comptés une fois', async () => {
    const lot = (uids) => o.appeler(jetons.prof, 'classe.participant', { institutionId: instA, classeId: classeA, operation: 'ajouter', uids });
    await refusServeur(lot(['karim', 'lina']), 'etudiant');
    const nombre = async () => (await lireDoc(`institutions/${instA}/classes/${classeA}`)).participants;
    assert.equal(await nombre(), 1, 'un refus n\'ajoute personne');
    await lot(['karim', 'sara']);
    await lot(['karim', 'sara']);
    assert.equal(await nombre(), 2);
    await o.appeler(jetons.prof, 'classe.participant', { institutionId: instA, classeId: classeA, operation: 'exclure', uid: 'karim' });
    assert.equal(await nombre(), 1);
    assert.deepEqual((await lireDoc(`institutions/${instA}/members/karim`)).cibles, ['RSS_L2']);
  });

  test('rapport : chiffres sans nom, limités à l\'établissement et au droit', async () => {
    const jour = new Date();
    await setDoc(doc(admin, `institutions/${instA}/absences/x1`), { etudiantId: 'sara', matiereId: 'algo', date: Timestamp.fromDate(jour), justifiee: true });
    await setDoc(doc(admin, `institutions/${instB}/absences/x1`), { etudiantId: 'lina', matiereId: 'algo', date: Timestamp.fromDate(jour), justifiee: false });
    const r = await o.appeler(jetons.scolA, 'rapports.lire', { institutionId: instA });
    assert.deepEqual(r.promos.map((p) => [p.promoId, p.etudiants, p.absences, p.justifiees]), [['RSS_L2', 2, 1, 1]]);
    assert.equal(r.finances, null);
    assert.ok(!/sara|M1|Fictive/i.test(JSON.stringify(r.promos)));
    assert.equal((await o.appeler(jetons.scolA, 'rapports.lire', { institutionId: instA, filiere: 'DSI' })).promos.length, 0);
    await refusServeur(o.appeler(jetons.prof, 'rapports.lire', { institutionId: instA }), 'interdit');
    await refusServeur(o.appeler(jetons.scolA, 'rapports.lire', { institutionId: instB }), 'interdit');
  });

  test('fil : une publication programmée reste invisible, commentaires modérés', async () => {
    const C = `institutions/${instA}/classes/${classeA}/annonces`;
    const annonce = (publieLe) => ({ texte: 'Bonjour', auteurId: 'prof', auteurNom: 'prof Test', publieLe, commentaires: true, epingle: false, creeLe: Timestamp.now() });
    await accepte(setDoc(doc(F('prof'), `${C}/a1`), annonce(Timestamp.fromMillis(Date.now() - 1000))));
    await accepte(setDoc(doc(F('prof'), `${C}/a2`), annonce(Timestamp.fromMillis(Date.now() + 1e7))));
    await accepte(getDoc(doc(F('sara'), `${C}/a1`)));
    await refuse(getDoc(doc(F('sara'), `${C}/a2`)));
    await refuse(getDoc(doc(F('karim'), `${C}/a1`)));
    await refuse(getDoc(doc(F('lina'), `${C}/a1`)));
    await refuse(setDoc(doc(F('sara'), `${C}/a3`), { ...annonce(Timestamp.now()), auteurId: 'sara', auteurNom: 'sara Test' }));
    await accepte(setDoc(doc(F('sara'), `${C}/a1/commentaires/c1`), { texte: 'Merci', auteurId: 'sara', auteurNom: 'sara Test', le: serverTimestamp(), masque: false }));
    await accepte(updateDoc(doc(F('prof'), `${C}/a1/commentaires/c1`), { masque: true }));
    await refuse(getDoc(doc(F('sara'), `${C}/a1/commentaires/c1`)));
  });

  test('certificat vérifiable sans exposer le dossier', async () => {
    const d = await o.appeler(jetons.scolA, 'document.emettre', { institutionId: instA, matricule: 'M1', type: 'certificat' });
    const v = await o.appeler(null, 'public.verification', { code: d.verification });
    assert.deepEqual([v.titulaire, v.statut, v.numero], ['S. Fictive', 'valide', d.numero]);
    assert.doesNotMatch(JSON.stringify(v), /M1|sara@|RSS/);
    await o.appeler(jetons.scolA, 'document.annuler', { institutionId: instA, documentId: d.documentId, motif: 'Erreur' });
    assert.equal((await o.appeler(null, 'public.verification', { code: d.verification })).statut, 'annule');
  });
});

describe('Scénario 3 : A et B sont étanches', () => {
  test('aucune lecture ni écriture croisée, pour chaque collection', async () => {
    const collections = ['members', 'filieres', 'structures', 'modules', 'matieres', 'edt', 'examens', 'identite', 'config_calcul', 'classes', 'cours', 'devoirs', 'rendus', 'notes', 'absences', 'resultats', 'publications', 'salles', 'inscriptions', 'candidatures', 'documents', 'reclamations', 'frais', 'encaissements', 'clotures', 'journal', 'acces_support', 'tickets', 'annonces_plateforme'];
    for (const c of collections) {
      for (const uid of ['directionA', 'scolA', 'sara']) {
        await refuse(getDocs(collection(F(uid), `institutions/${instB}/${c}`)));
        await refuse(getDoc(doc(F(uid), `institutions/${instB}/${c}/algo`)));
        await refuse(setDoc(doc(F(uid), `institutions/${instB}/${c}/intrusion`), { x: 1 }));
      }
    }
    await refuse(getDoc(doc(F('directionA'), `institutions/${instB}`)));
    await refuse(getDocs(collection(F('directionA'), 'institutions')));
    await refusServeur(o.appeler(jetons.adminA, 'abonnement.consulter', { institutionId: instB }), 'interdit');
  });

  test('le propriétaire ne lit ni notes, ni messages, ni pièces d\'étudiants', async () => {
    for (const c of ['members', 'notes', 'rendus', 'resultats', 'salles', 'inscriptions', 'frais', 'documents']) {
      await refuse(getDocs(collection(F('pdg', true), `institutions/${instA}/${c}`)));
    }
    await accepte(getDocs(collection(F('pdg', true), 'institutions')));
    await refusServeur(o.appeler(pdg, 'plateforme.acces.diagnostic', { institutionId: instA, demandeId: 'x' }), 'acces-support');
    const { demandeId } = await o.appeler(pdg, 'plateforme.acces.demander', { institutionId: instA, motif: 'Import bloqué', heures: 2 });
    await refusServeur(o.appeler(pdg, 'plateforme.acces.diagnostic', { institutionId: instA, demandeId }), 'acces-support');
    await o.appeler(jetons.adminA, 'support.repondre', { institutionId: instA, demandeId, accorde: true });
    const r = await o.appeler(pdg, 'plateforme.acces.diagnostic', { institutionId: instA, demandeId });
    assert.equal(r.volumes.inscriptions, 2);
    await o.appeler(jetons.adminA, 'support.repondre', { institutionId: instA, demandeId, accorde: false });
    await refusServeur(o.appeler(pdg, 'plateforme.acces.diagnostic', { institutionId: instA, demandeId }), 'acces-support');
  });

  test('un élève et un enseignant n\'obtiennent aucune information commerciale', async () => {
    for (const uid of ['sara', 'prof', 'scolA']) {
      await refusServeur(o.appeler(jetons[uid], 'abonnement.consulter', { institutionId: instA }), 'interdit');
      for (const c of ['offres', 'contrats', 'factures', 'paiements', 'devis']) await refuse(getDocs(collection(F(uid), `${P}/${c}`)));
      assert.doesNotMatch(JSON.stringify((await getDoc(doc(F(uid), `institutions/${instA}`))).data()), /montant|prix|total|solde/);
    }
  });

  test('mes appartenances : les miennes seulement', async () => {
    const mes = (uid, de = uid) => getDocs(query(collectionGroup(F(uid), 'members'), where('uid', '==', de)));
    assert.equal((await mes('prof')).size, 2);
    assert.equal((await mes('sara')).size, 1);
    await refuse(mes('sara', 'prof'));
    await refuse(getDocs(collectionGroup(F('sara'), 'members')));
  });

  test('fichiers : dépôt dans son espace, lecture par lien vérifié de cinq minutes', async () => {
    const S = (uid) => session(uid).storage(`gs://${PROJET}.firebasestorage.app`);
    const octets = new Uint8Array([37, 80, 68, 70]);
    const chemin = `institutions/${instA}/rendus/sara/1700000000001_tp.pdf`;
    await accepte(uploadBytes(ref(S('sara'), chemin), octets, { contentType: 'application/pdf' }));
    await refuse(uploadBytes(ref(S('sara'), chemin), octets));
    await refuse(uploadBytes(ref(S('sara'), `institutions/${instB}/rendus/sara/1_x.pdf`), octets));
    await refuse(uploadBytes(ref(S('sara'), `institutions/${instA}/cours/sara/1_x.pdf`), octets));
    await refuse(getDownloadURL(ref(S('sara'), chemin)));
    await setDoc(doc(admin, `institutions/${instA}/rendus/tp1_sara`), { fichier: chemin }, { merge: true });
    for (const uid of ['karim', 'scolA']) await refusServeur(o.appeler(jetons[uid], 'fichier.ouvrir', { institutionId: instA, chemin }), 'interdit');
    // L'enseignant commun ne peut pas passer par B pour lire un fichier de A.
    await refusServeur(o.appeler(jetons.prof, 'fichier.ouvrir', { institutionId: instB, chemin }), 'interdit');
    const { billet } = await o.appeler(jetons.prof, 'fichier.ouvrir', { institutionId: instA, chemin });
    const r = await o.telecharger(billet);
    assert.deepEqual([r.status, r.headers.get('content-type'), (await r.arrayBuffer()).byteLength], [200, 'application/pdf', 4]);
    assert.equal((await o.telecharger('faux')).status, 410);
  });

  test('écriture hors ligne : elle reste dans A après un passage dans B, et meurt si l\'accès est retiré', async () => {
    const db = F('prof');
    const cours = (inst) => ({ matiereId: 'algo', enseignantId: 'prof', classeId: '', cible: 'RSS_L2', titre: `Cours ${inst}`, contenu: 'x', fichiers: [], statut: 'publie', createdAt: Timestamp.now() });
    await getDoc(doc(db, `institutions/${instA}/members/prof`));
    await disableNetwork(db);
    const dansA = setDoc(doc(db, `institutions/${instA}/cours/horsligne`), cours('A'));
    const dansB = setDoc(doc(db, `institutions/${instB}/cours/horsligne`), cours('B'));
    dansB.catch(() => {});
    await o.appeler(jetons.directionB, 'membre.statut', { institutionId: instB, uid: 'prof', statut: 'suspendu' });
    await enableNetwork(db);
    await accepte(dansA);
    await refuse(dansB);
    assert.equal((await lireDoc(`institutions/${instA}/cours/horsligne`)).titre, 'Cours A');
    assert.equal(await lireDoc(`institutions/${instB}/cours/horsligne`), undefined);
    await refuse(getDoc(doc(F('prof'), `institutions/${instB}/matieres/algo`)));
    await o.appeler(jetons.directionB, 'membre.statut', { institutionId: instB, uid: 'prof', statut: 'actif' });
    await accepte(getDoc(doc(F('prof'), `institutions/${instB}/matieres/algo`)));
  });

  test('un rôle ne s\'obtient pas seul', async () => {
    await refuse(updateDoc(doc(F('sara'), `institutions/${instA}/members/sara`), { roles: ['administrateur'] }));
    await refuse(setDoc(doc(F('intrus'), `institutions/${instA}/members/intrus`), { uid: 'intrus', roles: ['administrateur'], statut: 'actif' }));
    await refusServeur(o.appeler(jetons.scolA, 'membre.roles', { institutionId: instA, uid: 'prof', roles: ['administrateur'] }), 'interdit');
    await refusServeur(o.appeler(jetons.adminA, 'membre.roles', { institutionId: instA, uid: 'directionA', roles: ['direction'] }), 'soi-meme');
    const { code } = await o.appeler(pdg, 'plateforme.code', { institutionId: instA });
    await creerCompte('postulant');
    await refusServeur(o.appeler(jetons.postulant, 'adhesion.demander', { code, role: 'administrateur' }), 'invalide');
    assert.equal((await o.appeler(jetons.postulant, 'adhesion.demander', { code, role: 'enseignant' })).statut, 'enAttente');
    await refuse(getDocs(collection(F('postulant'), `institutions/${instA}/members`)));
  });

  test('délégation limitée à un campus', async () => {
    await inviterEtAccepter(instA, 'agentNord', ['scolarite'], { campus: ['nord'] });
    await refuse(getDocs(collection(F('agentNord'), `institutions/${instA}/inscriptions`)));
    await accepte(getDocs(query(collection(F('agentNord'), `institutions/${instA}/inscriptions`), where('campusId', 'in', ['nord']))));
    await refusServeur(o.appeler(jetons.agentNord, 'etudiant.sortir', { institutionId: instA, matricule: 'M1', motif: 'x' }), 'campus');
  });
});

describe('Scénario 4 : aucun double encaissement', () => {
  let C;
  const ev = (plus) => ({ id: 'e1', type: 'reussi', transaction: 't1', factureId: C.factureId, institutionId: '', beneficiaire: 'UNITRACK-DEMO', montant: 99_000_000, devise: 'MRU', ...plus });
  const nEtabs = async () => (await getCountFromServer(collection(admin, 'institutions'))).data().count;

  test('référence en double, devise différente, rejet motivé', async () => {
    C = await commander('Université Fictive C', 'directionC');
    await refusServeur(declarer(C, 1000, 'VIR X', { devise: 'EUR' }), 'devise');
    await refusServeur(declarer(C, 1000, 'vir-002'), 'reference'); // celle de A, écrite autrement
    const p = await declarer(C, 99_000_000, 'VIR C1');
    await refusServeur(o.appeler(pdg, 'paiement.rejeter', { paiementId: p.paiementId }), 'invalide');
    await o.appeler(pdg, 'paiement.rejeter', { paiementId: p.paiementId, motif: 'Virement introuvable' });
    await refusServeur(valider(p.paiementId, 99_000_000), 'paiement-clos');
    assert.equal((await lireDoc(`${P}/factures/${C.factureId}`)).paye, 0);
    await refusServeur(declarer(C, 99_000_000, 'VIR C2', { justificatif: { base64: Buffer.from('<script>').toString('base64') } }), 'fichier');
  });

  test('événements : signature, concordance, répétition et désordre', async () => {
    const avant = await nEtabs();
    assert.equal((await o.evenement(ev(), { signature: '00' })).statut, 401);
    assert.equal((await o.evenement(ev({ id: 'd', devise: 'EUR' }))).resultat, 'deviseDifferente');
    assert.equal((await o.evenement(ev({ id: 'b', beneficiaire: 'AUTRE' }))).resultat, 'beneficiaireDifferent');
    assert.equal((await o.evenement(ev({ id: 'i', institutionId: instA }))).resultat, 'etablissementDifferent');
    assert.equal((await o.evenement(ev({ id: 'r0', type: 'rembourse', transaction: 't0' }))).resultat, 'rembourseAvantReception');
    assert.equal((await o.evenement(ev({ id: 's0', transaction: 't0' }))).resultat, 'dejaRembourse');
    assert.equal(await nEtabs(), avant);
    const r = await Promise.all([1, 2, 3, 4].map(() => o.evenement(ev())));
    assert.deepEqual(r.map((x) => x.resultat).sort(), ['dejaTraite', 'dejaTraite', 'dejaTraite', 'encaisse']);
    assert.equal((await o.evenement(ev({ id: 'e2' }))).resultat, 'dejaEncaisse');
    assert.equal((await lireDoc(`${P}/factures/${C.factureId}`)).paye, 99_000_000);
    assert.equal(await nEtabs(), avant + 1);
  });

  test('avoir et remboursement : bornés, une fois, sans activation', async () => {
    const p = (await liste(`${P}/paiements`, where('factureId', '==', C.factureId))).find((x) => x.statut === 'valide');
    const rendre = (cle, montant) => o.appeler(pdg, 'paiement.rembourser', { cle, paiementId: p.id, montant, motif: 'Erreur', reference: 'R1' });
    await refusServeur(rendre('r1', 1000), 'remboursement');
    const avoir = () => o.appeler(pdg, 'facture.avoir', { cle: 'av1', factureId: C.factureId, montant: 9_000_000, motif: 'Remise' });
    const [x, y] = [await avoir(), await avoir()];
    assert.equal(x.numero, y.numero);
    await refusServeur(rendre('r2', 9_000_001), 'remboursement');
    await Promise.all([rendre('r3', 9_000_000), rendre('r3', 9_000_000)]);
    const f = await lireDoc(`${P}/factures/${C.factureId}`);
    assert.deepEqual([f.rembourse, f.credite, f.solde, f.statut], [9_000_000, 9_000_000, 0, 'payee']);
  });

  test('numéros de factures uniques et sans trou en parallèle', async () => {
    const e = await liste(`${P}/contrats`);
    await Promise.all(e.filter((c) => c.institutionId).map((c) => o.appeler(pdg, 'contrat.renouveler', { contratId: c.id })));
    const n = (await liste(`${P}/factures`)).map((f) => Number(f.numero.split('-')[2])).sort((a, b) => a - b);
    assert.deepEqual(n, n.map((_, i) => i + 1));
    // Redemander le renouvellement ne crée pas une seconde facture.
    assert.equal((await o.appeler(pdg, 'contrat.renouveler', { contratId: A.contratId })).dejaEmise, true);
  });
});

describe('Scénario 5 : échéance, grâce, lecture seule, renouvellement', () => {
  const allerAu = async (jours) => { await o.appeler(pdg, 'plateforme.horloge', { jours }); return o.appeler(pdg, 'plateforme.echeances'); };
  const acces = async (i) => (await lireDoc(`institutions/${i}`)).acces;
  const statut = async (c) => (await lireDoc(`${P}/contrats/${c.contratId}`)).statut;

  test('A se ferme en lecture, B continue selon son contrat', async () => {
    assert.ok((await allerAu(340)).rappels >= 2);
    assert.equal((await allerAu(340)).rappels, 0, 'un seul rappel par échéance');
    await allerAu(367);
    assert.deepEqual([await statut(A), await acces(instA)], ['grace', 'complet']);
    await allerAu(380);
    assert.deepEqual([await statut(A), await acces(instA)], ['expire', 'lectureSeule']);
    assert.deepEqual([await statut(B), await acces(instB)], ['grace', 'complet'], 'continuité pédagogique prévue au contrat de B');
    // Seul le responsable est prévenu.
    const avis = (await liste(`${P}/courriels`)).filter((c) => /lecture seule|échéance/.test(c.sujet)).map((c) => c.a);
    assert.ok(avis.every((a) => a.startsWith('direction')), avis.join());
    // Lecture et export restent possibles ; l'écriture non.
    await accepte(getDoc(doc(F('scolA'), `institutions/${instA}/matieres/algo`)));
    await refuse(setDoc(doc(F('scolA'), `institutions/${instA}/modules/x`), { nom: 'X', creditsTotal: 2 }));
    await refusServeur(o.appeler(jetons.scolA, 'etudiant.sortir', { institutionId: instA, matricule: 'M1', motif: 'x' }), 'lecture-seule');
    assert.equal((await o.appeler(jetons.adminA, 'export.lire', { institutionId: instA, collection: 'inscriptions' })).lignes.length, 2);
    await accepte(setDoc(doc(F('directionB'), `institutions/${instB}/modules/x`), { nom: 'X', creditsTotal: 2 }));
  });

  test('le responsable voit sa facture, règle, et A se rouvre sans perte', async () => {
    const ab = await o.appeler(jetons.adminA, 'abonnement.consulter', { institutionId: instA });
    const f = ab.factures.find((x) => x.statut === 'emise');
    const p = await o.appeler(jetons.adminA, 'abonnement.payer', { institutionId: instA, factureId: f.id, montant: f.total, devise: 'MRU', reference: 'VIR A3' });
    assert.equal(await acces(instA), 'lectureSeule', 'déclarer ne rouvre rien');
    assert.equal((await valider(p.paiementId, f.total)).active, true);
    assert.deepEqual([await statut(A), await acces(instA)], ['actif', 'complet']);
    assert.equal((await liste(`institutions/${instA}/inscriptions`)).length, 2);
    await o.appeler(pdg, 'plateforme.horloge', { jours: 0 });
  });

  test('suspension motivée puis réactivation, sans toucher aux données', async () => {
    await o.appeler(pdg, 'plateforme.etat', { institutionId: instA, etat: 'suspendu', motif: 'Demande de la direction' });
    await refuse(getDoc(doc(F('scolA'), `institutions/${instA}/matieres/algo`)));
    await accepte(getDoc(doc(F('scolA'), `institutions/${instA}`)));
    await o.appeler(jetons.adminA, 'abonnement.consulter', { institutionId: instA });
    await o.appeler(pdg, 'plateforme.etat', { institutionId: instA, etat: 'actif', motif: 'Régularisé' });
    await accepte(getDoc(doc(F('scolA'), `institutions/${instA}/matieres/algo`)));
  });

  test('frais de scolarité : facultatifs, et jamais dans le chiffre d\'affaires', async () => {
    await inviterEtAccepter(instA, 'caisse', ['finances']);
    const creer = () => o.appeler(jetons.caisse, 'frais.creer', { institutionId: instA, cle: 'inscription', matricules: ['M1'], libelle: 'Inscription', echeances: [{ date: '2026-10-01', montant: 300_000 }, { date: '2027-01-01', montant: 200_000 }] });
    await refusServeur(creer(), 'module');
    await o.appeler(jetons.adminA, 'parametres.frais', { institutionId: instA, actif: true });
    const avant = JSON.stringify((await o.appeler(pdg, 'plateforme.indicateurs', { jours: 3660 })).montants);
    await creer();
    assert.equal((await creer()).crees, 0);
    const encaisser = (cle, montant) => o.appeler(jetons.caisse, 'frais.encaisser', { institutionId: instA, cle, fraisId: 'inscription_M1', montant, moyen: 'especes' });
    const [a, b] = await Promise.all([encaisser('e1', 200_000), encaisser('e1', 200_000)]);
    assert.equal(a.recu, b.recu);
    await o.appeler(jetons.caisse, 'frais.remise', { institutionId: instA, fraisId: 'inscription_M1', nature: 'bourse', montant: 100_000, motif: 'Mérite' });
    await refusServeur(encaisser('e2', 200_001), 'montant');
    const f = await lireDoc(`institutions/${instA}/frais/inscription_M1`);
    assert.deepEqual([f.paye, f.remise, f.solde, f.statut], [200_000, 100_000, 200_000, 'partiel']);
    assert.equal(JSON.stringify((await o.appeler(pdg, 'plateforme.indicateurs', { jours: 3660 })).montants), avant);
    await accepte(getDoc(doc(F('sara'), `institutions/${instA}/frais/inscription_M1`)));
    await refuse(getDoc(doc(F('prof'), `institutions/${instA}/frais/inscription_M1`)));
  });

  test('un essai et une facture non réglée ne sont pas des encaissements', async () => {
    const d = await o.appeler(null, 'public.demande', { offreId: 'pro', etablissement: 'Université Fictive D', contact: 'D', email: 'directiond@unitrack.test', pays: 'Mauritanie', etudiants: 50, type: 'essai' });
    await o.appeler(null, 'public.confirmer', { ...d, code: (await dernierCourriel('directiond@unitrack.test', 'Confirmez')).code });
    const avant = await o.appeler(pdg, 'plateforme.indicateurs', { jours: 3660 });
    const e = await o.appeler(pdg, 'essai.ouvrir', { demandeId: d.demandeId, jours: 15 });
    assert.equal((await o.appeler(pdg, 'essai.ouvrir', { demandeId: d.demandeId, jours: 15 })).institutionId, e.institutionId);
    const apres = await o.appeler(pdg, 'plateforme.indicateurs', { jours: 3660 });
    assert.equal(apres.nombres.essais.valeur, avant.nombres.essais.valeur + 1);
    assert.deepEqual(apres.montants.encaisse.valeurs, avant.montants.encaisse.valeurs);
    assert.deepEqual(apres.montants.recurrent.valeurs, avant.montants.recurrent.valeurs);
    const somme = apres.montants.encaisse.liste.reduce((s, x) => s + x.montant, 0);
    assert.equal(somme, apres.montants.encaisse.valeurs.MRU, 'le total est la somme de sa liste');
  });

  test('résiliation : lecture et export conservés, message transmis tracé', async () => {
    const d = (await liste(`${P}/contrats`)).find((c) => c.client?.email === 'directiond@unitrack.test');
    const resilier = () => o.appeler(pdg, 'contrat.resilier', { contratId: d.id, motif: 'Fin de l\'essai' });
    await refusServeur(o.appeler(jetons.adminA, 'contrat.resilier', { contratId: d.id, motif: 'x' }), 'interdit');
    await resilier();
    await refusServeur(resilier(), 'resilie');
    assert.equal((await lireDoc(`institutions/${d.institutionId}`)).acces, 'lectureSeule');
    assert.equal((await lireDoc(`institutions/${instA}`)).acces, 'complet');
    const c = await dernierCourriel('directiond@unitrack.test', 'Fin de votre contrat');
    await o.appeler(pdg, 'plateforme.courriel', { courrielId: c.id });
    assert.equal((await lireDoc(`${P}/courriels/${c.id}`)).statut, 'transmis');
  });
});

describe('Vie de l\'établissement et de la console', () => {
  const dansA = (jeton, action, d = {}) => o.appeler(jeton, action, { institutionId: instA, ...d });

  test('réglages, campus, quota de campus et enseignants d\'une classe', async () => {
    const e = await lireDoc(`institutions/${instA}`);
    const calendrier = { ...e.calendrier, joursOuvres: [0, 1, 2, 3, 5], feries: [{ date: '2026-11-28', nom: 'Fête nationale' }] };
    await dansA(jetons.adminA, 'parametres.enregistrer', { langue: 'fr', ville: 'Nouakchott', inscriptionEtudiants: 'validation', calendrier });
    assert.deepEqual((await lireDoc(`institutions/${instA}`)).calendrier.joursOuvres, [0, 1, 2, 3, 5]);
    await refusServeur(dansA(jetons.adminA, 'parametres.enregistrer', { langue: 'fr', calendrier: { ...calendrier, fuseau: 'Mars/Olympus' } }), 'fuseau');
    await refusServeur(dansA(jetons.prof, 'parametres.enregistrer', { langue: 'fr', calendrier }), 'interdit');
    const campus = (await dansA(jetons.scolA, 'structure.enregistrer', { type: 'campus', nom: 'Campus Nord' })).id;
    await refusServeur(dansA(jetons.scolA, 'structure.enregistrer', { type: 'campus', nom: 'De trop' }), 'quota-campus');
    await dansA(jetons.scolA, 'structure.enregistrer', { type: 'salle', nom: 'A101', places: 40, ...(campus ? { parentId: campus } : {}) });

    const [c] = await liste(`institutions/${instA}/classes`);
    await inviterEtAccepter(instA, 'prof2', ['enseignant']);
    await refusServeur(dansA(jetons.prof, 'classe.coenseignant', { classeId: c.id, uid: 'sara' }), 'enseignant');
    await dansA(jetons.prof, 'classe.coenseignant', { classeId: c.id, uid: 'prof2' });
    assert.deepEqual((await lireDoc(`institutions/${instA}/classes/${c.id}`)).enseignants, ['prof', 'prof2']);
    await dansA(jetons.prof, 'classe.modifier', { classeId: c.id, nom: 'Algo L2', ouverte: true, approbation: true, groupes: ['TD1', 'TD2'] });
    await dansA(jetons.prof, 'classe.participant', { classeId: c.id, operation: 'groupe', uid: 'sara', groupe: 'TD1' });
    await refusServeur(dansA(jetons.prof, 'classe.participant', { classeId: c.id, operation: 'groupe', uid: 'sara', groupe: 'TD9' }), 'groupe');
    await dansA(jetons.scolA, 'classe.archiver', { classeId: c.id, archivee: true });
    await refusServeur(dansA(jetons.prof, 'classe.code', { classeId: c.id, operation: 'renouveler' }), 'classe-archivee');
    await dansA(jetons.scolA, 'classe.archiver', { classeId: c.id, archivee: false });
    await dansA(jetons.prof, 'classe.code', { classeId: c.id, operation: 'renouveler' });
  });

  test('examens : conflits, brouillon invisible, annulation affichée', async () => {
    const examen = (plus = {}) => ({ matiereId: 'algo', session: 'normale', debut: '2027-01-18T08:00:00.000Z', minutes: 120, salle: 'A101', surveillantId: 'prof', visible: false, ...plus });
    const ici = (uid) => query(collection(F(uid), `institutions/${instA}/examens`), where('visible', '==', true), where('promoId', '==', 'RSS_L2'));
    await refusServeur(dansA(jetons.prof, 'examen.enregistrer', examen()), 'interdit');
    await refusServeur(dansA(jetons.scolA, 'examen.enregistrer', examen({ matiereId: 'absente' })), 'matiere');
    await refusServeur(dansA(jetons.scolA, 'examen.enregistrer', examen({ minutes: 5 })), 'invalide');
    const { id } = await dansA(jetons.scolA, 'examen.enregistrer', examen());
    // Brouillon : l'équipe le voit, pas l'étudiant.
    await accepte(getDoc(doc(F('prof'), `institutions/${instA}/examens/${id}`)));
    await refuse(getDoc(doc(F('sara'), `institutions/${instA}/examens/${id}`)));
    assert.equal((await accepte(getDocs(ici('sara')))).size, 0);
    await refuse(getDocs(collection(F('sara'), `institutions/${instA}/examens`)));
    await refuse(setDoc(doc(F('scolA'), `institutions/${instA}/examens/direct`), { visible: true, promoId: 'RSS_L2' }));

    await dansA(jetons.scolA, 'examen.enregistrer', examen({ id, visible: true }));
    assert.equal((await accepte(getDocs(ici('sara')))).size, 1);
    // Une heure plus tard : même salle, même promotion, même surveillant.
    const voisin = examen({ debut: '2027-01-18T09:00:00.000Z' });
    await refusServeur(dansA(jetons.scolA, 'examen.enregistrer', voisin), 'examen-conflit');
    await refusServeur(dansA(jetons.scolA, 'examen.enregistrer', { ...voisin, salle: ' a101 ', surveillantId: '' }), 'examen-conflit');
    const force = await dansA(jetons.scolA, 'examen.enregistrer', { ...voisin, confirmer: true });
    // Deux examens qui se touchent ne se gênent pas.
    const suivant = await dansA(jetons.scolA, 'examen.enregistrer', examen({ debut: '2027-01-18T11:00:00.000Z', session: 'rattrapage' }));
    const envois = await Promise.allSettled([1, 2].map(() => dansA(jetons.scolA, 'examen.enregistrer', examen({ debut: '2027-01-20T08:00:00.000Z' }))));
    assert.equal(envois.filter((x) => x.status === 'fulfilled').length, 1, 'deux agents en même temps : un seul passe');

    await dansA(jetons.scolA, 'examen.annuler', { id });
    assert.equal((await lireDoc(`institutions/${instA}/examens/${id}`)).annule, true, 'annoncé, il reste affiché');
    await refusServeur(dansA(jetons.scolA, 'examen.enregistrer', examen({ id })), 'examen-annule');
    for (const x of [force.id, suivant.id]) {
      await dansA(jetons.scolA, 'examen.annuler', { id: x });
      assert.equal(await lireDoc(`institutions/${instA}/examens/${x}`), undefined, 'un brouillon disparaît');
    }
  });

  test('logo : PNG seulement, par la direction, lu dans son établissement', async () => {
    await refusServeur(dansA(jetons.scolA, 'parametres.logo', { png: PNG }), 'interdit');
    await refusServeur(dansA(jetons.adminA, 'parametres.logo', { png: Buffer.from('<svg/>').toString('base64') }), 'logo');
    await refusServeur(dansA(jetons.adminA, 'parametres.logo', { png: 'A'.repeat(300_000) }), 'invalide');
    await dansA(jetons.adminA, 'parametres.logo', { png: PNG });
    const chemin = `institutions/${instA}/identite/logo`;
    assert.equal((await accepte(getDoc(doc(F('sara'), chemin)))).get('png'), PNG);
    await refuse(setDoc(doc(F('directionA'), chemin), { png: PNG }));
    await refuse(getDoc(doc(F('directionB'), chemin)));
  });

  test('candidature : déposée une fois, admise une fois, matricule attribué', async () => {
    const { code } = await lireDoc(`institutions/${instA}`);
    const info = await o.appeler(null, 'public.etablissement', { code });
    assert.ok(!('contratId' in info) && !('responsable' in info), 'rien de commercial');
    const c = (qui) => ({ code, prenom: qui, nom: 'Candidate', email: mail(qui), filiere: 'RSS', niveau: 'L2', message: '' });
    await o.appeler(null, 'public.candidature', c('mariem'));
    await refusServeur(o.appeler(null, 'public.candidature', c('mariem')), 'candidature');
    await o.appeler(null, 'public.candidature', c('ahmed'));
    const [m] = (await liste(`institutions/${instA}/candidatures`)).filter((x) => x.prenom === 'mariem');
    await refuse(getDocs(collection(F('prof'), `institutions/${instA}/candidatures`)));
    await dansA(jetons.scolA, 'candidature.statuer', { candidatureId: m.id, decision: 'complement', motif: 'Relevé manquant' });
    await dansA(jetons.scolA, 'candidature.statuer', { candidatureId: m.id, decision: 'admise' });
    await refusServeur(dansA(jetons.scolA, 'candidature.statuer', { candidatureId: m.id, decision: 'refusee', motif: 'x' }), 'candidature-close');
    const admise = await lireDoc(`institutions/${instA}/candidatures/${m.id}`);
    assert.equal((await lireDoc(`institutions/${instA}/inscriptions/${admise.matricule}`)).statut, 'active');
    assert.equal((await lireDoc(`institutions/${instA}/compteurs/effectifs`)).etudiants, 3);
  });

  test('redoublement et transfert gardent l\'histoire de l\'étudiant', async () => {
    const i = `institutions/${instA}/inscriptions/M1`;
    const avant = (await liste(`institutions/${instA}/notes`)).length;
    await dansA(jetons.scolA, 'etudiant.orienter', { matricule: 'M1', filiere: 'RSS', niveau: 'L2', nature: 'redoublement', annee: '2027-2028' });
    await dansA(jetons.scolA, 'etudiant.orienter', { matricule: 'M1', filiere: 'RSS', niveau: 'L3', nature: 'transfert', annee: '2027-2028' });
    await refusServeur(dansA(jetons.scolA, 'etudiant.orienter', { matricule: 'M1', filiere: 'RSS', niveau: 'M9', nature: 'transfert' }), 'promotion');
    const d = await lireDoc(i);
    assert.deepEqual([d.promoId, d.parcours.length, d.parcours[0].promoId], ['RSS_L3', 3, 'RSS_L2']);
    assert.ok((await lireDoc(`institutions/${instA}/members/sara`)).cibles.includes('RSS_L3'));
    assert.equal((await liste(`institutions/${instA}/notes`)).length, avant);
    await dansA(jetons.scolA, 'etudiant.orienter', { matricule: 'M1', filiere: 'RSS', niveau: 'L2', nature: 'reinscription' });
  });

  test('réclamation : lue par son auteur et les responsables, traitée une fois', async () => {
    const { reclamationId } = await dansA(jetons.sara, 'reclamation.deposer', { objet: 'note', reference: 'Algorithmique', texte: 'Vérifiez ma note de TP.' });
    await dansA(jetons.sara, 'reclamation.deposer', { objet: 'absence', reference: '', texte: 'J\'étais présente.' });
    const r = `institutions/${instA}/reclamations/${reclamationId}`;
    await accepte(getDoc(doc(F('sara'), r)));
    await accepte(getDoc(doc(F('scolA'), r)));
    for (const uid of ['karim', 'prof', 'lina', 'caisse']) await refuse(getDoc(doc(F(uid), r)));
    const n = JSON.stringify(await liste(`institutions/${instA}/notes`));
    const traiter = () => dansA(jetons.scolA, 'reclamation.traiter', { reclamationId, statut: 'acceptee', reponse: 'Transmis à l\'enseignant.' });
    await traiter();
    await refusServeur(traiter(), 'reclamation-close');
    assert.equal(JSON.stringify(await liste(`institutions/${instA}/notes`)), n, 'répondre ne change aucune note');
  });

  test('caisse : annulation tracée, journée close définitive', async () => {
    const encaisser = (cle) => dansA(jetons.caisse, 'frais.encaisser', { cle, fraisId: 'inscription_M1', montant: 50_000, moyen: 'especes' });
    await encaisser('e3');
    await dansA(jetons.caisse, 'frais.annuler', { encaissementId: 'e3', motif: 'Erreur de saisie' });
    await refusServeur(dansA(jetons.caisse, 'frais.annuler', { encaissementId: 'e3', motif: 'x' }), 'encaissement-clos');
    assert.equal((await lireDoc(`institutions/${instA}/frais/inscription_M1`)).paye, 200_000);
    const { jour } = await lireDoc(`institutions/${instA}/encaissements/e1`);
    assert.deepEqual(await dansA(jetons.caisse, 'frais.cloturer', { jour }), { total: 200_000, nombre: 1 });
    await refusServeur(encaisser('e4'), 'cloture');
    await refusServeur(dansA(jetons.caisse, 'frais.annuler', { encaissementId: 'e1', motif: 'x' }), 'cloture');
  });

  test('assistance, annonces et relances : administrateurs seulement', async () => {
    const { ticketId } = await dansA(jetons.adminA, 'ticket.ecrire', { sujet: 'Import', texte: 'Une ligne est refusée.', priorite: 'haute' });
    await refusServeur(dansA(jetons.prof, 'ticket.ecrire', { sujet: 'x', texte: 'x' }), 'interdit');
    await o.appeler(pdg, 'plateforme.ticket', { institutionId: instA, ticketId, texte: 'Vérifiez le code de filière.', statut: 'enCours' });
    assert.equal((await liste(`institutions/${instA}/tickets/${ticketId}/echanges`)).length, 2);
    await refuse(getDoc(doc(F('directionB'), `institutions/${instA}/tickets/${ticketId}`)));
    await o.appeler(pdg, 'plateforme.annonce', { titre: 'Maintenance', texte: 'Dimanche de 6 h à 7 h.', niveau: 'maintenance', institutions: [instA], jours: 30 });
    assert.equal((await liste(`institutions/${instB}/annonces_plateforme`)).length, 0);
    await refuse(getDocs(collection(F('sara'), `institutions/${instA}/annonces_plateforme`)));
    await o.appeler(pdg, 'plateforme.acces.demander', { institutionId: instA, motif: 'Import refusé', heures: 2 });
  });

  test('console : fiche, équipe, société, offre retirée, relance et saisie', async () => {
    const e = await lireDoc(`institutions/${instA}`);
    await o.appeler(pdg, 'plateforme.fiche', { institutionId: instA, nom: e.nom, sigle: 'UFA', pays: 'Mauritanie', ville: 'Nouakchott', contact: 'Direction A', email: 'directiona@unitrack.test' });
    assert.equal((await lireDoc(`institutions/${instA}`)).sigle, 'UFA');
    const q = await o.appeler(pdg, 'plateforme.consommation', { institutionId: instA });
    assert.deepEqual([q.etudiants, q.campus, q.classes], [3, 1, 1]);

    await creerCompte('comptable');
    await o.appeler(pdg, 'plateforme.equipe', { email: mail('comptable'), nom: 'Comptable', permissions: ['facturation', 'proprietaire'] });
    assert.deepEqual((await lireDoc(`${P}/equipe/comptable`)).permissions, ['facturation'], 'personne ne crée un second propriétaire');
    await refuse(getDocs(collection(F('comptable'), `${P}/factures`))); // sans second facteur
    await accepte(getDocs(collection(F('comptable', true), `${P}/factures`)));
    await refuse(getDocs(collection(F('comptable', true), `${P}/journal`)));

    await o.appeler(pdg, 'plateforme.societe', { nom: 'UniTrack (démonstration)', adresse: 'Nouakchott', pays: 'Mauritanie', email: 'facturation@unitrack.test', telephone: '', identifiant: '', banque: 'Banque fictive', compte: 'DEMO-0001', mentions: '' });
    const c = await commander('Université Fictive E', 'directionE');
    await o.appeler(pdg, 'facture.relancer', { factureId: c.factureId });
    assert.ok(await dernierCourriel(c.email, 'Rappel'));
    const p = await o.appeler(pdg, 'paiement.saisir', { factureId: c.factureId, montant: 1_000_000, devise: 'MRU', reference: 'GUICHET 1' });
    assert.equal((await lireDoc(`${P}/paiements/${p.paiementId}`)).statut, 'declare', 'une saisie attend encore sa validation');
    const suivi = await o.appeler(null, 'public.suivi', { demandeId: c.demandeId, suivi: c.suivi });
    assert.deepEqual([suivi.factures.length, suivi.contrats.length], [1, 1]);
    await refusServeur(o.appeler(null, 'public.suivi', { demandeId: c.demandeId, suivi: 'x'.repeat(c.suivi.length) }), 'introuvable');
    await o.appeler(pdg, 'offre.visibilite', { offreId: 'pro', publiee: false });
    assert.ok(!(await o.appeler(null, 'public.offres')).offres.some((x) => x.id === 'pro'));
    await o.appeler(pdg, 'offre.visibilite', { offreId: 'pro', publiee: true });
  });

  test('responsable renouvelé : l\'ancien lien meurt ; un membre peut partir', async () => {
    const etabD = (await liste('institutions')).find((x) => x.nom.endsWith(' D'));
    const ancien = (await dernierCourriel('directiond@unitrack.test', 'accès')).lien.split('/').pop();
    await o.appeler(null, 'public.invitation', { jeton: ancien });
    await o.appeler(pdg, 'plateforme.invitation', { institutionId: etabD.id, email: 'autred@unitrack.test', contact: 'Autre' });
    await refusServeur(o.appeler(null, 'public.invitation', { jeton: ancien }), 'invitation');
    const neuf = (await dernierCourriel('autred@unitrack.test', 'accès')).lien.split('/').pop();
    assert.equal((await o.appeler(null, 'public.invitation', { jeton: neuf })).email, 'autred@unitrack.test');

    await refusServeur(dansA(jetons.adminA, 'adhesion.quitter'), 'responsable');
    await dansA(jetons.prof2, 'adhesion.quitter');
    await refuse(getDoc(doc(F('prof2'), `institutions/${instA}/matieres/algo`)));
  });
});

/**
 * Données fictives obtenues, pour les tests d'écran de l'application : ils
 * affichent ainsi ce que le serveur produit réellement.
 */
async function figer(fichier) {
  const base = {}, simple = (v) => {
    if (v instanceof Timestamp) return { $date: v.toMillis() };
    if (Array.isArray(v)) return v.map(simple);
    if (v && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, simple(x)]));
    return v;
  };
  const copier = async (racine, noms) => {
    for (const n of noms) for (const { id, ...d } of await liste(`${racine}/${n}`)) base[`${racine}/${n}/${id}`] = simple(d);
  };
  await copier(P, ['equipe', 'offres', 'demandes', 'devis', 'contrats', 'factures', 'paiements', 'avoirs', 'remboursements', 'courriels', 'invitations', 'journal', 'annonces', 'parametres']);
  for (const { id, ...e } of await liste('institutions')) {
    base[`institutions/${id}`] = simple(e);
    await copier(`institutions/${id}`, ['members', 'filieres', 'structures', 'modules', 'matieres', 'examens', 'identite', 'classes', 'devoirs', 'rendus', 'notes', 'absences', 'inscriptions', 'candidatures', 'documents', 'reclamations', 'frais', 'encaissements', 'clotures', 'compteurs', 'journal', 'tickets', 'annonces_plateforme', 'acces_support']);
    for (const c of await liste(`institutions/${id}/classes`)) {
      await copier(`institutions/${id}/classes/${c.id}`, ['participants', 'annonces', 'prive']);
      for (const a of await liste(`institutions/${id}/classes/${c.id}/annonces`)) await copier(`institutions/${id}/classes/${c.id}/annonces/${a.id}`, ['commentaires']);
    }
    for (const x of await liste(`institutions/${id}/tickets`)) await copier(`institutions/${id}/tickets/${x.id}`, ['echanges']);
    for (const x of await liste(`institutions/${id}/rendus`)) await copier(`institutions/${id}/rendus/${x.id}`, ['versions']);
  }
  for (const { id, ...u } of await liste('users')) base[`users/${id}`] = simple(u);
  const derniere = (await liste(`${P}/demandes`)).find((x) => (x.client ?? x).etablissement?.endsWith(' E'));
  const reponses = {
    'public.offres': await o.appeler(null, 'public.offres'),
    'plateforme.indicateurs': await o.appeler(pdg, 'plateforme.indicateurs', { jours: 90 }),
    'plateforme.consommation': await o.appeler(pdg, 'plateforme.consommation', { institutionId: instA }),
    'abonnement.consulter': await o.appeler(jetons.adminA, 'abonnement.consulter', { institutionId: instA }),
    'rapports.lire': await o.appeler(jetons.adminA, 'rapports.lire', { institutionId: instA }),
    'public.etablissement': await o.appeler(null, 'public.etablissement', { code: (await lireDoc(`institutions/${instA}`)).code }),
  };
  writeFileSync(fichier, `${JSON.stringify({ instA, instB, demande: derniere?.id, base, reponses }, null, 1)}\n`);
}
