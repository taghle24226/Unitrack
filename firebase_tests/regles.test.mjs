import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails as refuse,
  assertSucceeds as accepte,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, deleteDoc, deleteField, doc, getDoc, getDocs, query,
  setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';
import { ref, uploadBytes } from 'firebase/storage';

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
  test('seule la scolarité publie', async () => {
    const r = { etudiantId: 'lea', anneeUniv: '2025-2026', semestre: 'S1', moyenneGenerale: 12, publie: true };
    await accepte(setDoc(doc(base('admin'), 'resultats/2025-2026_S1_lea'), r));
    await refuse(setDoc(doc(base('prof'), 'resultats/2025-2026_S1_lea'), r));
    await refuse(setDoc(doc(base('lea'), 'resultats/2025-2026_S1_lea'), r));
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
  test('20 Mo maximum', () => refuse(deposer('lea', 'rendus/lea/gros.bin', 20 * 1024 * 1024 + 1)));
});
