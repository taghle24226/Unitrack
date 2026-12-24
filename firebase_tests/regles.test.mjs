import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails as refuse,
  assertSucceeds as accepte,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, deleteDoc, deleteField, doc, getDoc, getDocs, query,
  runTransaction, serverTimestamp, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';
import { deleteObject, getBytes, ref, uploadBytes } from 'firebase/storage';

const lire = (f) => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8');
let env;

const compte = (uid, role, autres = {}) => ({
  uid, email: `${uid}@test.fr`, prenom: uid, nom: 'Test', role,
  filiere: role === 'etudiant' ? 'RSS - Réseau Système Sécurité' : '',
  niveau: role === 'etudiant' ? 'L2' : '',
  createdAt: Timestamp.now(), matieres: [], compteValide: true, ...autres,
});
const base = (uid) => env.authenticatedContext(uid, { email: `${uid}@test.fr` }).firestore();
const rendu = (uid, autres = {}) => ({
  devoirId: 'd1', etudiantId: uid, texte: 'Mon travail', statut: 'rendu',
  rendusAt: Timestamp.now(), enseignantId: 'prof', matiereId: 'algo',
  etudiantNom: `${uid} Test`, devoirTitre: 'TP 1', ...autres,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-unitrack',
    firestore: { rules: lire('firestore.rules') },
    storage: { rules: lire('storage.rules') },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const docs = {
      'utilisateurs/lea': compte('lea', 'etudiant'),
      'utilisateurs/karim': compte('karim', 'etudiant'),
      'utilisateurs/autre': compte('autre', 'etudiant', { niveau: 'L3' }),
      'utilisateurs/neuf': compte('neuf', 'etudiant', { filiere: '', niveau: '' }),
      'utilisateurs/prof': compte('prof', 'enseignant'),
      'utilisateurs/prof2': compte('prof2', 'enseignant'),
      'utilisateurs/attente': compte('attente', 'enseignant', { compteValide: false }),
      'utilisateurs/admin': compte('admin', 'scolarite'),
      'utilisateurs/admin2': compte('admin2', 'scolarite'),
      'matieres/algo': { nom: 'Algo', enseignantId: 'prof', promoId: 'RSS_L2', credits: 4, coefficient: 2 },
      'matieres/algoL3': { nom: 'Algo L3', enseignantId: 'prof2', promoId: 'RSS_L3', credits: 4, coefficient: 2 },
      'cours/pub': { matiereId: 'algo', enseignantId: 'prof', titre: 'A', contenu: 'x', statut: 'publie' },
      'cours/brouillon': { matiereId: 'algo', enseignantId: 'prof', titre: 'B', contenu: 'x', statut: 'brouillon' },
      'devoirs/d1': { matiereId: 'algo', enseignantId: 'prof', promoId: 'RSS_L2', titre: 'TP 1', consigne: 'x', deadline: Timestamp.now() },
      'notes/algo_lea': { matiereId: 'algo', etudiantId: 'lea', td: 12 },
      'edt/RSS_L2': { creneaux: [], estActuelle: true },
      'resultats/2025-2026_S1_lea': { etudiantId: 'lea', publie: true },
      'resultats/2025-2026_S2_lea': { etudiantId: 'lea', publie: false },
      'salles/promo_RSS_L2': { nom: 'Promo', filiere: 'RSS', niveau: 'L2', type: 'promo' },
    };
    await Promise.all(Object.entries(docs).map(([c, d]) => setDoc(doc(db, c), d)));
  });
});

describe('Comptes', () => {
  const inscrire = (role, autres = {}) =>
    setDoc(doc(base('nouveau'), 'utilisateurs/nouveau'), compte('nouveau', role, autres));
  test('un étudiant peut s’inscrire', () => accepte(inscrire('etudiant')));
  test('un enseignant s’inscrit en attente', () => accepte(inscrire('enseignant', { compteValide: false })));
  test('un enseignant ne se valide pas lui-même', () => refuse(inscrire('enseignant')));
  test('la scolarité ne se valide pas elle-même', () => refuse(inscrire('scolarite')));
  test('impossible de créer le profil d’un autre', () =>
    refuse(setDoc(doc(base('nouveau'), 'utilisateurs/victime'), compte('victime', 'etudiant'))));
  test('un étudiant ne change pas de rôle', () =>
    refuse(updateDoc(doc(base('lea'), 'utilisateurs/lea'), { role: 'scolarite' })));
  test('un compte en attente ne se valide pas', () =>
    refuse(updateDoc(doc(base('attente'), 'utilisateurs/attente'), { compteValide: true })));
  test('la scolarité valide un compte', () =>
    accepte(updateDoc(doc(base('admin'), 'utilisateurs/attente'), { compteValide: true })));
  test('la promotion se renseigne une fois', async () => {
    const promo = { filiere: 'RSS - Réseau Système Sécurité', niveau: 'L2' };
    await accepte(updateDoc(doc(base('neuf'), 'utilisateurs/neuf'), promo));
    await refuse(updateDoc(doc(base('neuf'), 'utilisateurs/neuf'), { niveau: 'L3' }));
  });
  test('un étudiant ne lit pas les autres profils', async () => {
    await refuse(getDoc(doc(base('lea'), 'utilisateurs/karim')));
    await refuse(getDocs(collection(base('lea'), 'utilisateurs')));
  });
  test('un enseignant liste les étudiants', () =>
    accepte(getDocs(query(collection(base('prof'), 'utilisateurs'),
      where('role', '==', 'etudiant'), where('niveau', '==', 'L2')))));
  test('un compte en attente n’accède à rien', async () => {
    await refuse(getDocs(collection(base('attente'), 'utilisateurs')));
    await refuse(getDoc(doc(base('attente'), 'matieres/algo')));
  });
  test('sans connexion, rien n’est lisible', () =>
    refuse(getDoc(doc(env.unauthenticatedContext().firestore(), 'matieres/algo'))));
  test('les données privées restent privées', async () => {
    await accepte(setDoc(doc(base('lea'), 'utilisateurs/lea/prive/notifications'), { lues: [] }));
    await refuse(getDoc(doc(base('admin'), 'utilisateurs/lea/prive/notifications')));
  });
});

describe('Cours et devoirs', () => {
  const cours = (uid, matiereId) => ({ matiereId, enseignantId: uid, titre: 'T', contenu: 'C', fichiers: [], statut: 'publie' });
  test('un brouillon est invisible pour l’étudiant', async () => {
    await accepte(getDocs(query(collection(base('lea'), 'cours'),
      where('matiereId', '==', 'algo'), where('statut', '==', 'publie'))));
    await refuse(getDoc(doc(base('lea'), 'cours/brouillon')));
  });
  test('l’enseignant publie dans sa matière', () => accepte(setDoc(doc(base('prof'), 'cours/n'), cours('prof', 'algo'))));
  test('pas dans celle d’un autre', () => refuse(setDoc(doc(base('prof'), 'cours/n'), cours('prof', 'algoL3'))));
  test('un étudiant ne publie pas', () => refuse(setDoc(doc(base('lea'), 'cours/n'), cours('lea', 'algo'))));
  test('l’enseignant publie son brouillon', () => accepte(updateDoc(doc(base('prof'), 'cours/brouillon'), { statut: 'publie' })));
  test('les devoirs sont réservés à la promotion', async () => {
    const devoirs = (uid, p) => getDocs(query(collection(base(uid), 'devoirs'), where('promoId', '==', p)));
    await accepte(devoirs('lea', 'RSS_L2'));
    await refuse(devoirs('autre', 'RSS_L2'));
  });
});

describe('Rendus', () => {
  const id = (uid) => `rendus/d1_${uid}`;
  test('l’étudiant dépose puis remplace', async () => {
    await accepte(setDoc(doc(base('lea'), id('lea')), rendu('lea')));
    await accepte(setDoc(doc(base('lea'), id('lea')), rendu('lea', { texte: 'v2' })));
  });
  test('il ne se note pas', () => refuse(setDoc(doc(base('lea'), id('lea')), rendu('lea', { note: 20 }))));
  test('il ne signe pas pour un autre', async () => {
    await refuse(setDoc(doc(base('lea'), id('karim')), rendu('karim')));
    await refuse(setDoc(doc(base('lea'), id('lea')), rendu('lea', { etudiantNom: 'karim Test' })));
  });
  test('une autre promotion ne dépose pas', () => refuse(setDoc(doc(base('autre'), id('autre')), rendu('autre'))));
  test('l’enseignant corrige, le rendu est figé', async () => {
    await accepte(setDoc(doc(base('lea'), id('lea')), rendu('lea')));
    const correction = { note: 15, feedback: 'Bien', statut: 'corrige', corrigeAt: Timestamp.now() };
    await refuse(updateDoc(doc(base('prof2'), id('lea')), correction));
    await refuse(updateDoc(doc(base('prof'), id('lea')), { ...correction, note: 25 }));
    await refuse(updateDoc(doc(base('prof'), id('lea')), { ...correction, texte: 'falsifié' }));
    await accepte(updateDoc(doc(base('prof'), id('lea')), correction));
    await refuse(setDoc(doc(base('lea'), id('lea')), rendu('lea', { texte: 'trop tard' })));
    await refuse(getDoc(doc(base('karim'), id('lea'))));
  });
});

describe('Heure de dépôt', () => {
  const envoyer = (autres) => setDoc(doc(base('lea'), 'rendus/d1_lea'), rendu('lea', autres));
  test('l’heure du serveur est acceptée avec sa mention', async () => {
    await accepte(envoyer({ rendusAt: serverTimestamp(), horodatage: 'serveur', deposeLocalAt: Timestamp.fromMillis(0) }));
    const r = (await getDoc(doc(base('prof'), 'rendus/d1_lea'))).data();
    assert.ok(Math.abs(r.rendusAt.toMillis() - Date.now()) < 60000);
    assert.equal(r.deposeLocalAt.toMillis(), 0);
  });
  test('une heure d’appareil ne se fait pas passer pour celle du serveur', async () => {
    await refuse(envoyer({ rendusAt: Timestamp.fromMillis(Date.now() - 3600e3), horodatage: 'serveur' }));
    await refuse(envoyer({ horodatage: 'certifié' }));
  });
  test('une version précédente dépose encore, sans la mention', () => accepte(envoyer({})));
  test('renvoyer deux fois ne crée qu’un rendu', async () => {
    const r = { rendusAt: serverTimestamp(), horodatage: 'serveur' };
    await accepte(envoyer(r));
    await accepte(envoyer(r));
    const liste = await getDocs(query(collection(base('prof'), 'rendus'), where('enseignantId', '==', 'prof')));
    assert.equal(liste.size, 1);
  });
});

describe('Notes, absences, résultats', () => {
  test('l’étudiant lit ses notes seulement', async () => {
    const notes = (uid, e) => getDocs(query(collection(base(uid), 'notes'), where('etudiantId', '==', e)));
    await accepte(notes('lea', 'lea'));
    await refuse(notes('karim', 'lea'));
  });
  test('l’étudiant ne modifie pas ses notes', () => refuse(updateDoc(doc(base('lea'), 'notes/algo_lea'), { td: 20 })));
  test('l’enseignant saisit et efface une classe entière', async () => {
    const db = base('prof');
    const lot = writeBatch(db);
    for (let i = 0; i < 60; i++) {
      lot.set(doc(db, `notes/algo_e${i}`), { etudiantId: `e${i}`, matiereId: 'algo', td: 10, updatedAt: Timestamp.now() }, { merge: true });
    }
    await accepte(lot.commit());
    await accepte(setDoc(doc(db, 'notes/algo_lea'), { etudiantId: 'lea', matiereId: 'algo', td: deleteField() }, { merge: true }));
    await accepte(getDocs(query(collection(db, 'notes'), where('matiereId', '==', 'algo'))));
  });
  test('une note hors barème est refusée', () =>
    refuse(setDoc(doc(base('prof'), 'notes/algo_lea'), { etudiantId: 'lea', matiereId: 'algo', td: 21 })));
  test('un autre enseignant ne lit ni n’écrit', async () => {
    await refuse(getDoc(doc(base('prof2'), 'notes/algo_lea')));
    await refuse(setDoc(doc(base('prof2'), 'notes/algo_lea'), { etudiantId: 'lea', matiereId: 'algo', td: 2 }));
  });
  test('appel : ajout puis retrait', async () => {
    const chemin = 'absences/algo_202601050830_lea';
    const absence = { etudiantId: 'lea', matiereId: 'algo', date: Timestamp.now(), justifiee: false };
    await accepte(setDoc(doc(base('prof'), chemin), absence));
    await refuse(deleteDoc(doc(base('lea'), chemin)));
    await accepte(deleteDoc(doc(base('prof'), chemin)));
  });
  test('seuls les résultats publiés sont visibles', async () => {
    const liste = (...f) => getDocs(query(collection(base('lea'), 'resultats'), where('etudiantId', '==', 'lea'), ...f));
    await accepte(liste(where('publie', '==', true)));
    await refuse(liste());
  });
  test('seule la scolarité publie (format des versions précédentes)', async () => {
    const r = { etudiantId: 'lea', anneeUniv: '2026-2027', semestre: 'S1', moyenneGenerale: 12, publie: true };
    await refuse(setDoc(doc(base('prof'), 'resultats/2026-2027_S1_lea'), r));
    await refuse(setDoc(doc(base('lea'), 'resultats/2026-2027_S1_lea'), r));
    await accepte(setDoc(doc(base('admin'), 'resultats/2026-2027_S1_lea'), r));
  });
  test('un résultat publié n’est jamais remplacé en silence', async () => {
    const chemin = 'resultats/2025-2026_S1_lea';
    const r = { etudiantId: 'lea', anneeUniv: '2025-2026', semestre: 'S1', moyenneGenerale: 19, publie: true };
    await refuse(setDoc(doc(base('admin'), chemin), r));
    await refuse(updateDoc(doc(base('admin'), chemin), { moyenneGenerale: 19 }));
    await refuse(deleteDoc(doc(base('admin'), chemin)));
  });
  test('la même matière sur deux années garde deux notes', async () => {
    const db = base('prof');
    const n = (annee) => ({ etudiantId: 'lea', matiereId: 'algo', anneeUniv: annee, td: 9, updatedAt: serverTimestamp() });
    await accepte(setDoc(doc(db, 'notes/algo_lea_2025-2026'), n('2025-2026')));
    await accepte(setDoc(doc(db, 'notes/algo_lea_2026-2027'), n('2026-2027')));
    await refuse(setDoc(doc(db, 'notes/algo_lea_2026-2027'), n('2025-2026')));
    await refuse(setDoc(doc(db, 'notes/algo_lea'), n('2026-2027')));
    await refuse(setDoc(doc(db, 'notes/algo_lea_hier'), n('hier')));
  });
});

describe('Publication des résultats', () => {
  const ID = '2026-2027_S1_RSS_L2';
  const avecBase = (uid, f) => f(base(uid));
  const dossier = (uid, autres = {}) => ({
    anneeUniv: '2026-2027', semestre: 'S1', promoId: 'RSS_L2', version: 1, versionFinale: 0,
    etat: 'preparation', jeton: `jeton-${uid}`, total: 2, auteurId: uid, auteurNom: `${uid} Test`,
    motif: '', debutAt: serverTimestamp(), ...autres,
  });
  const resultat = (etudiantId, version, autres = {}) => ({
    etudiantId, anneeUniv: '2026-2027', semestre: 'S1', moyenneGenerale: 12, mention: 'Assez Bien',
    statut: 'Admis', publie: true, verrouille: true, publicationId: ID, version,
    publieAt: serverTimestamp(), ...autres,
  });
  const ouvrir = (uid, autres) => setDoc(doc(base(uid), `publications/${ID}`), dossier(uid, autres));
  const deposer = (uid, version, etudiants, jeton = `jeton-${uid}`) => {
    const db = base(uid);
    const lot = writeBatch(db);
    for (const e of etudiants) {
      lot.set(doc(db, `publications/${ID}/versions/${version}/resultats/${e}`), { ...resultat(e, version), jeton });
    }
    return lot.commit();
  };
  const valider = (uid, version, etudiants, autres = {}) => avecBase(uid, (db) => runTransaction(db, async (tx) => {
    const ref = doc(db, `publications/${ID}`);
    await tx.get(ref);
    for (const e of etudiants) tx.set(doc(db, `resultats/2026-2027_S1_${e}`), resultat(e, version, autres));
    tx.update(ref, { etat: 'finale', versionFinale: version, valideeAt: serverTimestamp() });
  }));
  const vusPar = async (uid) => (await getDocs(query(collection(base(uid), 'resultats'),
    where('etudiantId', '==', uid), where('publie', '==', true), where('anneeUniv', '==', '2026-2027')))).docs.map((d) => d.data());
  const entete = (uid, version) => setDoc(doc(base(uid), `publications/${ID}/versions/${version}`),
    { etat: 'preparation', jeton: `jeton-${uid}`, total: 2, auteurId: uid, auteurNom: `${uid} Test`, motif: '', debutAt: serverTimestamp() });

  test('dépôt invisible, puis visible d’un coup', async () => {
    await accepte(ouvrir('admin'));
    await accepte(entete('admin', 1));
    await accepte(deposer('admin', 1, ['lea', 'karim']));
    assert.equal((await vusPar('lea')).length, 0);
    await refuse(getDoc(doc(base('lea'), `publications/${ID}/versions/1/resultats/lea`)));
    await refuse(getDoc(doc(base('lea'), `publications/${ID}`)));
    await accepte(valider('admin', 1, ['lea', 'karim']));
    assert.equal((await vusPar('lea'))[0].version, 1);
  });

  test('401 résultats : panne entre deux lots, reprise, puis validation', async () => {
    const tous = Array.from({ length: 401 }, (_, i) => (i === 0 ? 'lea' : `e${i}`));
    await accepte(ouvrir('admin', { total: 401 }));
    await accepte(deposer('admin', 1, tous.slice(0, 400)));
    // Panne : le second lot n’est jamais parti. Rien n’est visible, et le
    // dossier reste « preparation ».
    assert.equal((await vusPar('lea')).length, 0);
    assert.equal((await getDoc(doc(base('admin2'), `publications/${ID}`))).data().etat, 'preparation');
    // Un autre agent reprend ; l’ancien ne peut plus rien écrire ni valider.
    await accepte(ouvrir('admin2', { total: 401 }));
    await refuse(deposer('admin', 1, tous.slice(400)));
    await refuse(valider('admin', 1, tous));
    await accepte(deposer('admin2', 1, tous.slice(0, 400)));
    await accepte(deposer('admin2', 1, tous.slice(400)));
    await accepte(valider('admin2', 1, tous));
    assert.equal((await vusPar('lea')).length, 1);
    const publies = await getDocs(query(collection(base('admin'), 'resultats'), where('anneeUniv', '==', '2026-2027')));
    assert.equal(publies.size, 401);
  });

  test('deux agents au même instant : un seul obtient le dossier', async () => {
    const reserver = (uid) => avecBase(uid, (db) => runTransaction(db, async (tx) => {
      const ref = doc(db, `publications/${ID}`);
      if ((await tx.get(ref)).exists()) throw new Error('déjà réservé');
      tx.set(ref, dossier(uid));
    }));
    const issues = await Promise.allSettled([reserver('admin'), reserver('admin2')]);
    assert.deepEqual(issues.map((i) => i.status).sort(), ['fulfilled', 'rejected']);
  });

  test('une version validée est figée', async () => {
    await ouvrir('admin'); await entete('admin', 1); await deposer('admin', 1, ['lea', 'karim']); await valider('admin', 1, ['lea', 'karim']);
    await refuse(deposer('admin', 1, ['lea']));
    await refuse(entete('admin', 1));
    await refuse(setDoc(doc(base('admin'), 'resultats/2026-2027_S1_lea'), resultat('lea', 1, { moyenneGenerale: 20 })));
    await refuse(setDoc(doc(base('admin'), 'resultats/2026-2027_S1_lea'), resultat('lea', 2, { moyenneGenerale: 20 })));
  });

  test('rectifier exige un motif et garde l’ancienne version', async () => {
    await ouvrir('admin'); await entete('admin', 1); await deposer('admin', 1, ['lea']); await valider('admin', 1, ['lea']);
    const v2 = { version: 2, versionFinale: 1, jeton: 'jeton-admin2' };
    await refuse(ouvrir('admin2', v2));
    await refuse(ouvrir('admin2', { ...v2, version: 3, motif: 'Erreur de saisie' }));
    await refuse(ouvrir('admin2', { ...v2, auteurNom: 'Quelqu’un d’autre', motif: 'Erreur de saisie' }));
    await refuse(ouvrir('admin2', { ...v2, debutAt: Timestamp.fromMillis(0), motif: 'Erreur de saisie' }));
    await accepte(ouvrir('admin2', { ...v2, motif: 'Erreur de saisie' }));
    assert.equal((await vusPar('lea'))[0].version, 1);
    await accepte(deposer('admin2', 2, ['lea']));
    await accepte(valider('admin2', 2, ['lea'], { moyenneGenerale: 14 }));
    assert.equal((await vusPar('lea'))[0].moyenneGenerale, 14);
    const v1 = await getDoc(doc(base('admin'), `publications/${ID}/versions/1/resultats/lea`));
    assert.equal(v1.data().moyenneGenerale, 12);
  });

  test('l’heure de publication est celle du serveur', async () => {
    await ouvrir('admin'); await deposer('admin', 1, ['lea']);
    await refuse(valider('admin', 1, ['lea'], { publieAt: Timestamp.fromMillis(0) }));
  });

  test('les anciens résultats entrent dans l’historique avant d’être rectifiés', async () => {
    const ancien = { etudiantId: 'lea', anneeUniv: '2026-2027', semestre: 'S1', moyenneGenerale: 9, publie: true };
    await accepte(setDoc(doc(base('admin'), 'resultats/2026-2027_S1_lea'), ancien));
    await accepte(ouvrir('admin', { version: 2, versionFinale: 1, motif: 'Note corrigée' }));
    const v1 = `publications/${ID}/versions/1`;
    await accepte(setDoc(doc(base('admin'), `${v1}/resultats/lea`), ancien));
    await accepte(setDoc(doc(base('admin'), v1), { etat: 'finale', origine: 'anterieure', total: 1 }));
    await refuse(setDoc(doc(base('admin'), `${v1}/resultats/lea`), { ...ancien, moyenneGenerale: 20 }));
    await accepte(deposer('admin', 2, ['lea']));
    await accepte(valider('admin', 2, ['lea']));
    assert.equal((await vusPar('lea'))[0].version, 2);
  });

  test('ni l’enseignant ni l’étudiant ne publient', async () => {
    for (const uid of ['prof', 'lea', 'attente']) {
      await refuse(ouvrir(uid));
      await refuse(getDoc(doc(base(uid), `publications/${ID}`)));
    }
  });
});

describe('Scolarité', () => {
  const config = { poidsTD: 0.3, poidsTP: 0.2, poidsExam: 0.5, seuilMatiere: 8, seuilModule: 10, seuilSemestre: 10 };
  test('elle gère modules, matières, emplois du temps et barème', async () => {
    const db = base('admin');
    await accepte(setDoc(doc(db, 'modules/m'), { nom: 'M', creditsTotal: 6 }));
    await accepte(setDoc(doc(db, 'matieres/n'), { nom: 'N', enseignantId: '', promoId: 'RSS_L2', credits: 3, coefficient: 1 }));
    await accepte(setDoc(doc(db, 'edt/RSS_L2'), { creneaux: [] }));
    await accepte(setDoc(doc(db, 'config_calcul/defaut'), config));
    await refuse(setDoc(doc(db, 'config_calcul/defaut'), { ...config, poidsTD: 3 }));
  });
  test('personne d’autre ne peut le faire', async () => {
    for (const uid of ['lea', 'prof']) {
      await refuse(setDoc(doc(base(uid), 'edt/RSS_L2'), { creneaux: [] }));
      await refuse(setDoc(doc(base(uid), 'config_calcul/defaut'), config));
      await refuse(updateDoc(doc(base(uid), 'matieres/algo'), { enseignantId: uid }));
    }
  });
  test('l’étudiant lit l’emploi du temps de sa promotion', async () => {
    await accepte(getDoc(doc(base('lea'), 'edt/RSS_L2')));
    await refuse(getDoc(doc(base('autre'), 'edt/RSS_L2')));
  });
});

describe('Messagerie', () => {
  const salle = (type) => ({ nom: 'S', filiere: 'RSS', niveau: 'L2', type, membres: [], accesNiveauxRequis: [] });
  const message = (uid, autres = {}) => ({ salleId: 'promo_RSS_L2', auteurId: uid, auteurNom: `${uid} Test`, texte: 'Salut', epingle: false, envoieAt: Timestamp.now(), ...autres });
  const envoyer = (uid, m) => {
    const db = base(uid);
    const s = doc(db, 'salles/promo_RSS_L2');
    return writeBatch(db).set(doc(collection(s, 'messages')), m)
      .update(s, { dernierMessage: 'Salut', dernierMessageAt: Timestamp.now(), dernierAuteurId: uid }).commit();
  };
  test('discuter dans sa promotion', async () => {
    await accepte(envoyer('lea', message('lea')));
    await accepte(getDocs(collection(base('karim'), 'salles/promo_RSS_L2/messages')));
  });
  test('une autre promotion est exclue', async () => {
    await refuse(envoyer('autre', message('autre')));
    await refuse(getDocs(collection(base('autre'), 'salles/promo_RSS_L2/messages')));
  });
  test('on n’écrit pas au nom d’un autre', async () => {
    await refuse(envoyer('lea', message('karim')));
    await refuse(envoyer('lea', message('lea', { auteurNom: 'karim Test' })));
  });
  test('ouvrir une salle de matière absente la crée', async () => {
    const s = doc(base('lea'), 'salles/matiere_algo');
    await accepte(getDoc(s));
    await accepte(setDoc(s, salle('matiere')));
    await refuse(setDoc(doc(base('lea'), 'salles/matiere_algoL3'), salle('matiere')));
  });
  test('créer un groupe et lister les salles', async () => {
    await accepte(setDoc(doc(base('lea'), 'salles/groupe1'), salle('groupeRevision')));
    await accepte(getDocs(query(collection(base('lea'), 'salles'), where('filiere', '==', 'RSS'), where('niveau', '==', 'L2'))));
  });
});

describe('Fichiers', () => {
  const deposer = (uid, chemin, taille = 10) =>
    uploadBytes(ref(env.authenticatedContext(uid).storage(), chemin), new Uint8Array(taille));
  test('chacun dépose dans son dossier', async () => {
    await accepte(deposer('lea', `rendus/lea/${Date.now()}_a.txt`));
    await refuse(deposer('lea', 'rendus/karim/a.txt'));
    await refuse(deposer('lea', 'divers/lea/a.txt'));
  });
  test('un fichier déposé ne se remplace ni ne se supprime', async () => {
    const chemin = `rendus/lea/${Date.now()}_b.txt`;
    await accepte(deposer('lea', chemin));
    await refuse(deposer('lea', chemin));
    await refuse(deleteObject(ref(env.authenticatedContext('lea').storage(), chemin)));
  });
  test('sans connexion, ni dépôt ni lecture', async () => {
    const chemin = `cours/prof/${Date.now()}_c.txt`;
    await accepte(deposer('prof', chemin));
    await accepte(getBytes(ref(env.authenticatedContext('lea').storage(), chemin)));
    const anonyme = env.unauthenticatedContext().storage();
    await refuse(getBytes(ref(anonyme, chemin)));
    await refuse(uploadBytes(ref(anonyme, 'cours/prof/x.txt'), new Uint8Array(1)));
  });
  test('20 Mo maximum', () => refuse(deposer('lea', 'rendus/lea/gros.bin', 20 * 1024 * 1024 + 1)));
});
