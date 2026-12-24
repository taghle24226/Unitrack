// Copie les données de l'ancienne application (un seul établissement, à la
// racine) vers UN établissement choisi, sur les émulateurs LOCAUX uniquement.
//
//   node scripts/migration.mjs inventaire --projet P
//   node scripts/migration.mjs simuler    --projet P --institution ID
//   node scripts/migration.mjs appliquer  --projet P --institution ID --sauvegarde dossier
//   node scripts/migration.mjs verifier   --projet P --institution ID
//   node scripts/migration.mjs annuler    --projet P --institution ID
//   node scripts/migration.mjs fermer | rouvrir --projet P --institution ID
//
// Les anciens documents ne sont jamais modifiés ni supprimés. Voir
// docs/MIGRATION.md.
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { DocumentReference, GeoPoint, Timestamp, getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { planifier as planifierNotes } from '../../firebase_tests/migration_notes.mjs';

/** Anciennes collections, avec leurs sous-collections. */
export const ANCIENNES = {
  utilisateurs: ['prive'], modules: [], matieres: [], edt: [], config_calcul: [], cours: [], devoirs: [], rendus: [],
  notes: [], absences: [], resultats: [], publications: ['versions/resultats'], salles: ['messages'],
};
const DOSSIERS = ['cours', 'devoirs', 'rendus', 'messages'];
const LOT = 200;

const sha = (v) => createHash('sha256').update(v).digest('hex');

/** Valeur Firestore → JSON sans perte de type, clés triées. */
function encoder(v) {
  if (v instanceof Timestamp) return { $t: [v.seconds, v.nanoseconds] };
  if (v instanceof DocumentReference) return { $ref: v.path };
  if (v instanceof GeoPoint) return { $geo: [v.latitude, v.longitude] };
  if (Buffer.isBuffer(v)) return { $oct: v.toString('base64') };
  if (Array.isArray(v)) return v.map(encoder);
  if (v && typeof v === 'object') return Object.fromEntries(Object.keys(v).sort().map((k) => [k, encoder(v[k])]));
  return v;
}
const empreinte = (d) => sha(JSON.stringify(encoder(d)));
const parLots = (l, n) => Array.from({ length: Math.ceil(l.length / n) }, (_, i) => l.slice(i * n, i * n + n));

export function ouvrir(projet) {
  for (const n of ['FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST']) {
    const hote = (process.env[n] ?? '').split(':')[0];
    if (!['127.0.0.1', 'localhost'].includes(hote)) {
      throw new Error(`${n} doit désigner un émulateur local. Ce script ne parle à aucun projet réel.`);
    }
  }
  const app = initializeApp({ projectId: projet, storageBucket: `${projet}.firebasestorage.app` }, `migration-${projet}-${Date.now()}`);
  return { app, db: getFirestore(app), auth: getAuth(app), seau: getStorage(app).bucket(), fermer: () => deleteApp(app) };
}

// ── Lecture de l'ancienne base ──────────────────────────────────────────────

async function lireAnciennes({ db, seau }) {
  const docs = new Map();
  const lire = async (col, suite) => {
    const s = await col.get();
    for (const d of s.docs) docs.set(d.ref.path, d.data());
    if (!suite.length) return;
    const [nom, ...reste] = suite;
    // listDocuments : une version peut exister sans son en-tête.
    for (const r of await col.listDocuments()) await lire(r.collection(nom), reste);
  };
  await Promise.all(Object.entries(ANCIENNES).map(([c, sous]) => lire(db.collection(c), sous.length ? sous[0].split('/') : [])));
  const fichiers = new Map();
  for (const dossier of DOSSIERS) {
    for (const f of (await seau.getFiles({ prefix: `${dossier}/` }))[0]) {
      fichiers.set(f.name, { octets: Number(f.metadata.size), md5: f.metadata.md5Hash, type: f.metadata.contentType });
    }
  }
  return { docs, fichiers };
}
const deCollection = (docs, c) => [...docs].filter(([p]) => p.split('/').length === 2 && p.startsWith(`${c}/`)).map(([p, d]) => [p.split('/')[1], d]);

export async function inventaire(ctx) {
  const { docs, fichiers } = await lireAnciennes(ctx);
  const volumes = {};
  for (const p of docs.keys()) {
    const cle = p.split('/').filter((_, i) => i % 2 === 0).join('/');
    volumes[cle] = (volumes[cle] ?? 0) + 1;
  }
  return { volumes, fichiers: fichiers.size, octets: [...fichiers.values()].reduce((n, f) => n + f.octets, 0) };
}

// ── Correspondance ──────────────────────────────────────────────────────────

/** « https://…/o/cours%2Fuid%2Fx.pdf?alt=media&token=… » → « cours/uid/x.pdf » */
const cheminDe = (adresse) => {
  const m = /\/o\/([^?]+)/.exec(adresse ?? '');
  return m ? decodeURIComponent(m[1]) : adresse ?? '';
};
const codeFiliere = (f) => (f ?? '').split(' - ')[0].trim();

/**
 * Ce que deviendrait chaque ancien document. Aucune écriture.
 * [elements] : un document à créer. [ambigus] : à trancher par une personne.
 */
export async function planifier(ctx, institutionId) {
  const { db, auth } = ctx;
  const inst = await db.doc(`institutions/${institutionId}`).get();
  if (!inst.exists) throw new Error(`Établissement inconnu : ${institutionId}.`);
  const I = `institutions/${institutionId}`;
  const { docs, fichiers } = await lireAnciennes(ctx);
  const elements = [], ambigus = [], copies = [];
  const ajouter = (de, vers, donnees) => elements.push({ de, vers, donnees });
  const douter = (de, motif) => ambigus.push({ de, motif, donnees: docs.get(de) });

  const cal = inst.get('calendrier') ?? {};
  const anneeDe = (date) => {
    const [a, ...mj] = new Intl.DateTimeFormat('en-CA', { timeZone: cal.fuseau ?? 'Africa/Nouakchott' }).format(date).split('-');
    const debut = mj.join('-') >= (cal.debutAnnee ?? '09-01') ? Number(a) : Number(a) - 1;
    return `${debut}-${debut + 1}`;
  };
  const annee = anneeDe(new Date());
  // Date stable quand l'ancienne fiche n'en porte aucune : sinon chaque essai
  // croirait la source modifiée.
  const depuis = inst.get('creeLe') ?? new Timestamp(0, 0);

  // Fichiers : même contenu, nouvelle adresse. Un message porte sa salle.
  const adresses = new Map();
  const deplacer = (adresse, de, salle) => {
    const ancien = cheminDe(adresse);
    if (!ancien) return adresse ?? '';
    if (!fichiers.has(ancien)) {
      douter(de, `fichier introuvable : ${ancien}`);
      return '';
    }
    const [dossier, auteur, ...nom] = ancien.split('/');
    const vers = `${I}/${dossier}/${auteur}/${salle ? `${salle}~` : ''}${nom.join('_')}`;
    adresses.set(ancien, vers);
    if (!copies.some((c) => c.vers === vers)) copies.push({ de: ancien, vers, ...fichiers.get(ancien) });
    return vers;
  };

  // Comptes.
  const utilisateurs = deCollection(docs, 'utilisateurs').sort(([a, x], [b, y]) =>
    (x.createdAt?.toMillis?.() ?? 0) - (y.createdAt?.toMillis?.() ?? 0) || a.localeCompare(b));
  const verifies = new Map();
  for (const l of parLots(utilisateurs, 100)) {
    for (const u of (await auth.getUsers(l.map(([uid]) => ({ uid })))).users) verifies.set(u.uid, u.emailVerified);
  }
  const parEmail = new Map();
  for (const [uid, u] of utilisateurs) {
    const e = (u.email ?? '').toLowerCase();
    parEmail.set(e, [...(parEmail.get(e) ?? []), uid]);
  }
  const filieres = new Map();
  const offrir = (code, niveau, nom) => {
    const f = filieres.get(code) ?? { nom: code, niveaux: new Set() };
    if (nom && f.nom === code) f.nom = nom;
    if (niveau) f.niveaux.add(niveau);
    filieres.set(code, f);
  };
  const serie = `E-${annee.slice(0, 4)}`;
  let dernier = (await db.doc(`${I}/compteurs/${serie}`).get()).get('dernier') ?? 0;
  const debutSerie = dernier;
  for (const [uid, u] of utilisateurs) {
    const de = `utilisateurs/${uid}`, email = (u.email ?? '').toLowerCase();
    if (!verifies.has(uid)) { douter(de, 'aucun compte de connexion'); continue; }
    if (!email || parEmail.get(email).length > 1) { douter(de, 'email absent ou partagé par plusieurs comptes'); continue; }
    if (!['etudiant', 'enseignant', 'scolarite'].includes(u.role)) { douter(de, `rôle inconnu : ${u.role}`); continue; }
    const code = u.role === 'etudiant' ? codeFiliere(u.filiere) : '', niveau = code ? u.niveau ?? '' : '';
    const promoId = code && niveau ? `${code}_${niveau}` : '';
    if (promoId) offrir(code, niveau, (u.filiere ?? '').split(' - ').slice(1).join(' - ').trim());
    // Un droit de direction n'est jamais supposé : sans validation explicite,
    // le compte attend une décision de l'établissement.
    const actif = u.role === 'scolarite' ? u.compteValide === true : u.compteValide !== false;
    if (u.role === 'scolarite' && u.compteValide === undefined) douter(de, 'scolarité jamais validée : accès mis en attente');
    if (u.role === 'etudiant' && !promoId) douter(de, 'étudiant sans promotion : compte copié, inscription à faire');
    let matricule = '';
    if (promoId) {
      const cle = `${I}/cles_etudiants/${sha(email)}`;
      matricule = (await db.doc(cle).get()).get('matricule') ?? `${serie}-${String(++dernier).padStart(5, '0')}`;
      ajouter(de, `${I}/inscriptions/${matricule}`, {
        prenom: u.prenom ?? '', nom: u.nom ?? '', email, matricule, filiere: code, niveau, groupe: '', campusId: '', promoId, statut: 'active', uid, annee,
        creeLe: u.createdAt ?? depuis,
        parcours: [{ annee, promoId, groupe: '', le: u.createdAt ?? depuis, motif: 'migration' }],
      });
      ajouter(de, cle, { matricule });
    }
    ajouter(de, `${I}/members/${uid}`, {
      uid, email, emailVerifie: verifies.get(uid), etablissement: inst.get('nom'), prenom: u.prenom ?? '', nom: u.nom ?? '', roles: [u.role],
      statut: actif ? 'actif' : 'enAttente', droits: [], campus: [], classes: [], cibles: promoId ? [promoId] : [], promoId, filiere: code, niveau,
      groupe: '', campusId: '', matricule, createdAt: u.createdAt ?? depuis,
    });
    ajouter(de, `users/${uid}`, { prenom: u.prenom ?? '', nom: u.nom ?? '', email, createdAt: u.createdAt ?? depuis });
  }
  const membres = new Set(elements.filter((e) => e.vers.startsWith(`${I}/members/`)).map((e) => e.vers.split('/')[3]));

  // Études.
  const matieres = new Map(deCollection(docs, 'matieres'));
  for (const [id, m] of matieres) {
    const [code, niveau] = (m.promoId ?? '').split('_');
    if (!code || !niveau) { douter(`matieres/${id}`, 'promotion illisible'); continue; }
    offrir(code, niveau);
    ajouter(`matieres/${id}`, `${I}/matieres/${id}`, m);
  }
  for (const [id, m] of deCollection(docs, 'modules')) {
    if (m.filiere && m.niveau) offrir(codeFiliere(m.filiere), m.niveau);
    ajouter(`modules/${id}`, `${I}/modules/${id}`, m);
  }
  for (const c of ['edt', 'config_calcul', 'absences', 'resultats', 'publications']) {
    for (const [id, d] of deCollection(docs, c)) ajouter(`${c}/${id}`, `${I}/${c}/${id}`, d);
  }
  for (const [p, d] of docs) if (p.startsWith('publications/') && p.split('/').length > 2) ajouter(p, `${I}/${p}`, d);
  for (const [code, f] of filieres) {
    ajouter('utilisateurs', `${I}/filieres/${code}`, { code, nom: f.nom, niveaux: [...f.niveaux].sort(), active: true, campusId: '' });
  }
  for (const [id, c] of deCollection(docs, 'cours')) {
    const m = matieres.get(c.matiereId);
    if (!m) { douter(`cours/${id}`, `matière inconnue : ${c.matiereId}`); continue; }
    ajouter(`cours/${id}`, `${I}/cours/${id}`, {
      ...c, cible: m.promoId, classeId: '', fichiers: (c.fichiers ?? []).map((f) => deplacer(f, `cours/${id}`)).filter(Boolean),
    });
  }
  const devoirs = new Map(deCollection(docs, 'devoirs'));
  for (const [id, d] of devoirs) {
    if (!matieres.has(d.matiereId)) { douter(`devoirs/${id}`, `matière inconnue : ${d.matiereId}`); continue; }
    ajouter(`devoirs/${id}`, `${I}/devoirs/${id}`, {
      ...d, cible: d.promoId, classeId: '', ...(d.fichierConsigne ? { fichierConsigne: deplacer(d.fichierConsigne, `devoirs/${id}`) } : {}),
    });
  }
  for (const [id, r] of deCollection(docs, 'rendus')) {
    if (!devoirs.has(r.devoirId) || !membres.has(r.etudiantId)) { douter(`rendus/${id}`, 'devoir ou étudiant inconnu'); continue; }
    ajouter(`rendus/${id}`, `${I}/rendus/${id}`, { ...r, ...(r.fichier ? { fichier: deplacer(r.fichier, `rendus/${id}`) } : {}) });
  }

  // Notes : une année sûre, ou une décision humaine.
  const notes = deCollection(docs, 'notes');
  const p = planifierNotes({
    notes: notes.map(([id, n]) => ({ ...n, id, updatedAt: n.updatedAt?.toDate?.() })),
    resultats: deCollection(docs, 'resultats').map(([, r]) => r),
    matieres: [...matieres].map(([id, m]) => ({ ...m, id })), anneeDe,
  });
  const datees = new Map(p.copier.map((c) => [c.id, c]));
  for (const [id, n] of notes) {
    if (n.anneeUniv) ajouter(`notes/${id}`, `${I}/notes/${id}`, n);
    else if (datees.has(id)) ajouter(`notes/${id}`, `${I}/notes/${datees.get(id).cible}`, { ...n, anneeUniv: datees.get(id).annee });
  }
  for (const a of [...p.ambigues, ...p.ignorees, ...p.dejaFaites.map((d) => ({ ...d, motif: 'remplacée par une note datée' }))]) douter(`notes/${a.id}`, a.motif);

  // Discussions et réglages personnels.
  for (const [chemin, d] of docs) {
    const s = chemin.split('/');
    if (s[0] === 'salles') {
      ajouter(chemin, `${I}/${chemin}`, d.fichier?.url ? { ...d, fichier: { ...d.fichier, url: deplacer(d.fichier.url, chemin, s[1]) } } : d);
    } else if (s[0] === 'utilisateurs' && s[2] === 'prive') {
      if (membres.has(s[1])) ajouter(chemin, `${I}/members/${s[1]}/prive/${s[3]}`, d);
      else douter(chemin, 'compte non copié');
    }
  }
  for (const f of fichiers.keys()) if (!adresses.has(f)) ambigus.push({ de: `fichier ${f}`, motif: 'aucun contenu ne le cite', donnees: null });

  return { institutionId, I, inst, elements, ambigus, copies, docs, fichiers, serie: { chemin: `${I}/compteurs/${serie}`, avant: debutSerie, dernier } };
}

/** Compare le plan à ce qui existe déjà : à créer, à jour, à reprendre, en conflit. */
async function comparer({ db }, plan) {
  const registre = db.collection(`plateforme/v1/migrations/${plan.institutionId}/elements`);
  const r = { creer: [], adopter: [], mettreAJour: [], faits: [], conflits: [] };
  for (const l of parLots(plan.elements, LOT)) {
    const cibles = await db.getAll(...l.map((e) => db.doc(e.vers)));
    const suivis = await db.getAll(...l.map((e) => registre.doc(sha(e.vers))));
    l.forEach((e, i) => {
      const c = cibles[i], s = suivis[i], h = empreinte(e.donnees);
      const x = { ...e, h, suivi: s.ref, cible: c };
      if (!c.exists) r.creer.push(x);
      // Identité déjà créée dans la nouvelle application : elle fait foi.
      else if (!s.exists && e.vers.startsWith('users/')) r.faits.push(x);
      else if (!s.exists) (empreinte(c.data()) === h ? r.adopter : r.conflits).push(x);
      else if (s.get('h') === h) r.faits.push(x);
      else if (s.get('maj').isEqual(c.updateTime)) r.mettreAJour.push(x);
      else r.conflits.push(x);
    });
  }
  return r;
}

const resume = (plan, c) => ({
  elements: plan.elements.length, creer: c.creer.length, adopter: c.adopter.length, mettreAJour: c.mettreAJour.length, faits: c.faits.length,
  conflits: c.conflits.map((x) => x.vers), ambigus: plan.ambigus.map(({ de, motif }) => ({ de, motif })), fichiers: plan.copies.length,
});

export async function simuler(ctx, institutionId) {
  const plan = await planifier(ctx, institutionId);
  return { ...resume(plan, await comparer(ctx, plan)), correspondance: plan.elements.map(({ de, vers }) => ({ de, vers })) };
}

// ── Sauvegarde ──────────────────────────────────────────────────────────────

/** Copie complète des anciennes données, relue et comparée avant d'écrire. */
export async function sauvegarder({ seau }, plan, dossier) {
  mkdirSync(join(dossier, 'fichiers'), { recursive: true });
  const documents = Object.fromEntries([...plan.docs].map(([p, d]) => [p, encoder(d)]).sort(([a], [b]) => a.localeCompare(b)));
  const fichiers = [];
  for (const [nom, f] of plan.fichiers) {
    const octets = (await seau.file(nom).download())[0];
    const local = sha(nom);
    writeFileSync(join(dossier, 'fichiers', local), octets);
    fichiers.push({ nom, local, sha256: sha(octets), ...f });
  }
  const corps = JSON.stringify({ documents, fichiers });
  writeFileSync(join(dossier, 'donnees.json'), corps);
  writeFileSync(join(dossier, 'empreinte.txt'), `${sha(corps)}\n`);
  controlerSauvegarde(dossier);
  return { documents: Object.keys(documents).length, fichiers: fichiers.length };
}

export function controlerSauvegarde(dossier) {
  const corps = readFileSync(join(dossier, 'donnees.json'), 'utf8');
  if (sha(corps) !== readFileSync(join(dossier, 'empreinte.txt'), 'utf8').trim()) throw new Error('Sauvegarde altérée : donnees.json');
  const s = JSON.parse(corps);
  for (const f of s.fichiers) {
    if (sha(readFileSync(join(dossier, 'fichiers', f.local))) !== f.sha256) throw new Error(`Sauvegarde altérée : ${f.nom}`);
  }
  return s;
}

// ── Copie ───────────────────────────────────────────────────────────────────

/** [arreterApres] simule une coupure, pour tester la reprise. */
export async function appliquer(ctx, institutionId, dossier, { arreterApres = Infinity } = {}) {
  const { db, seau } = ctx;
  const plan = await planifier(ctx, institutionId);
  if (plan.inst.get('acces') !== 'complet') throw new Error('Cet établissement n\'est pas ouvert en écriture.');
  const c = await comparer(ctx, plan);
  const effectif = async () => (await db.collection(`${plan.I}/inscriptions`).where('statut', '==', 'active').count().get()).data().count;
  const quota = plan.inst.get('quotas')?.etudiants;
  const nouveaux = c.creer.filter((x) => x.vers.startsWith(`${plan.I}/inscriptions/`)).length;
  if (quota != null && plan.inst.get('depassementAutorise') !== true && await effectif() + nouveaux > quota) {
    throw new Error(`Le quota de ${quota} étudiants serait dépassé (${await effectif()} + ${nouveaux}). Rien n'a été écrit.`);
  }
  await sauvegarder(ctx, plan, dossier);

  const racine = db.doc(`plateforme/v1/migrations/${institutionId}`);
  await racine.set({ statut: 'enCours', le: Timestamp.now() }, { merge: true });
  // Réservés avant d'être utilisés : une reprise ne les donne pas deux fois.
  if (plan.serie.dernier > plan.serie.avant) await db.doc(plan.serie.chemin).set({ dernier: plan.serie.dernier });

  let ecrits = 0;
  const suivre = async (l, maj) => {
    const lot = db.batch();
    l.forEach((x, i) => lot.set(x.suivi, { de: x.de, vers: x.vers, h: x.h, maj: maj(i) }));
    await lot.commit();
  };
  for (const l of parLots(c.adopter, LOT)) await suivre(l, (i) => l[i].cible.updateTime);
  for (const [liste, ecrire] of [
    [c.creer, (lot, x) => lot.create(db.doc(x.vers), x.donnees)],
    [c.mettreAJour, (lot, x) => lot.update(db.doc(x.vers), x.donnees, { lastUpdateTime: x.cible.updateTime })],
  ]) {
    for (const l of parLots(liste, LOT)) {
      const morceau = l.slice(0, Math.max(0, arreterApres - ecrits));
      if (morceau.length) {
        const lot = db.batch();
        morceau.forEach((x) => ecrire(lot, x));
        const r = await lot.commit();
        ecrits += morceau.length;
        if (ecrits < arreterApres) await suivre(morceau, (i) => r[i].writeTime);
      }
      if (ecrits >= arreterApres) throw new Error('Interruption simulée');
    }
  }
  for (const f of plan.copies) {
    const cible = seau.file(f.vers);
    if (!(await cible.exists())[0]) {
      await cible.save((await seau.file(f.de).download())[0], { contentType: f.type, resumable: false });
    }
    const [meta] = await cible.getMetadata();
    if (meta.md5Hash !== f.md5) throw new Error(`Copie différente de l'original : ${f.vers}`);
    await db.doc(`plateforme/v1/migrations/${institutionId}/fichiers/${sha(f.vers)}`).set({ de: f.de, vers: f.vers, md5: f.md5 });
  }
  for (const l of parLots(plan.ambigus, LOT)) {
    const lot = db.batch();
    for (const a of l) lot.set(db.doc(`plateforme/v1/migrations/${institutionId}/ambigus/${sha(a.de + a.motif)}`), a);
    await lot.commit();
  }
  await db.doc(`${plan.I}/compteurs/effectifs`).set({ etudiants: await effectif() }, { merge: true });
  await racine.set({ statut: 'copie', le: Timestamp.now(), elements: plan.elements.length, conflits: c.conflits.length }, { merge: true });
  return { ...resume(plan, c), ecrits };
}

// ── Rapprochement ───────────────────────────────────────────────────────────

const somme = (l, ...champs) => Math.round(l.reduce((n, d) => n + champs.reduce((m, k) => m + (typeof d[k] === 'number' ? d[k] : 0), 0), 0) * 100) / 100;

/** Volumes, totaux, références et fichiers : chaque écart est nommé. */
export async function verifier(ctx, institutionId) {
  const { db, seau } = ctx;
  const plan = await planifier(ctx, institutionId);
  const c = await comparer(ctx, plan);
  const ecarts = [];
  const attendre = (quoi, a, b) => { if (a !== b) ecarts.push(`${quoi} : ${a} attendu, ${b} trouvé`); };
  for (const x of c.creer) ecarts.push(`non copié : ${x.de} → ${x.vers}`);
  for (const x of c.conflits) ecarts.push(`en conflit : ${x.vers}`);
  for (const x of c.mettreAJour) ecarts.push(`source modifiée depuis la copie : ${x.de}`);

  // Chaque ancien document est copié ou nommé parmi les cas ambigus.
  const traites = new Set([...plan.elements.map((e) => e.de), ...plan.ambigus.map((a) => a.de)]);
  for (const p of plan.docs.keys()) if (!traites.has(p)) ecarts.push(`oublié : ${p}`);

  const lignes = {};
  const copies = async (n) => {
    const l = plan.elements.filter((e) => e.vers.startsWith(`${plan.I}/${n}/`) && e.vers.split('/').length === 4);
    const lus = [];
    for (const m of parLots(l, LOT)) lus.push(...(await db.getAll(...m.map((e) => db.doc(e.vers)))).filter((d) => d.exists).map((d) => d.data()));
    return lus;
  };
  const apart = (n) => plan.ambigus.filter((a) => a.de.startsWith(`${n}/`) && a.donnees && !plan.elements.some((e) => e.de === a.de)).map((a) => a.donnees);
  for (const [n, champs] of [['notes', ['td', 'tp', 'examen']], ['resultats', ['moyenneGenerale', 'credits']], ['rendus', ['note']], ['matieres', ['credits', 'coefficient']], ['absences', []], ['devoirs', []], ['cours', []]]) {
    const avant = deCollection(plan.docs, n).map(([, d]) => d), apres = await copies(n), a = apart(n);
    lignes[n] = { avant: avant.length, copies: apres.length, ambigus: a.length, total: somme(avant, ...champs), totalCopies: somme(apres, ...champs), totalAmbigus: somme(a, ...champs) };
    attendre(`${n}, nombre`, avant.length, apres.length + a.length);
    attendre(`${n}, total`, lignes[n].total, Math.round((lignes[n].totalCopies + lignes[n].totalAmbigus) * 100) / 100);
  }
  const actives = await db.collection(`${plan.I}/inscriptions`).where('statut', '==', 'active').count().get();
  attendre('effectif', actives.data().count, (await db.doc(`${plan.I}/compteurs/effectifs`).get()).get('etudiants') ?? 0);

  // Références : tout ce qui est cité existe dans l'établissement.
  const presents = new Set(plan.elements.map((e) => e.vers));
  for (const e of plan.elements) {
    const s = e.vers.split('/');
    if (s.length === 4 && ['cours', 'devoirs', 'notes', 'absences'].includes(s[2]) && !presents.has(`${plan.I}/matieres/${e.donnees.matiereId}`)) {
      ecarts.push(`référence brisée : ${e.vers} cite la matière ${e.donnees.matiereId}`);
    }
  }
  for (const f of plan.copies) {
    const [ok] = await seau.file(f.vers).exists();
    if (!ok) ecarts.push(`fichier non copié : ${f.de}`);
    else attendre(`empreinte de ${f.vers}`, f.md5, (await seau.file(f.vers).getMetadata())[0].md5Hash);
  }
  return { ok: ecarts.length === 0, ecarts, lignes, fichiers: plan.copies.length, ambigus: plan.ambigus.map(({ de, motif }) => ({ de, motif })) };
}

// ── Retour arrière et fermeture ─────────────────────────────────────────────

/** Retire les seules copies intactes : ce qui a été saisi depuis est gardé. */
export async function annuler(ctx, institutionId) {
  const { db, seau } = ctx;
  const racine = db.doc(`plateforme/v1/migrations/${institutionId}`);
  const bilan = { retires: 0, gardes: [], fichiers: 0 };
  for (const s of (await racine.collection('elements').get()).docs) {
    const ref = db.doc(s.get('vers'));
    if (s.get('vers').startsWith('users/')) {
      const ailleurs = (await db.collectionGroup('members').where('uid', '==', ref.id).get()).docs.some((m) => m.ref.parent.parent.id !== institutionId);
      if (ailleurs) { bilan.gardes.push(s.get('vers')); continue; }
    }
    try {
      await ref.delete({ lastUpdateTime: s.get('maj') });
      await s.ref.delete();
      bilan.retires++;
    } catch (e) {
      if (e.code === 5) await s.ref.delete();
      else if (e.code === 9) bilan.gardes.push(s.get('vers'));
      else throw e;
    }
  }
  const cites = new Set();
  for (const v of bilan.gardes) JSON.stringify(encoder((await db.doc(v).get()).data() ?? {})).match(/institutions\/[^"]+/g)?.forEach((x) => cites.add(x));
  for (const f of (await racine.collection('fichiers').get()).docs) {
    if (cites.has(f.get('vers'))) continue;
    await seau.file(f.get('vers')).delete({ ignoreNotFound: true });
    await f.ref.delete();
    bilan.fichiers++;
  }
  for (const a of (await racine.collection('ambigus').get()).docs) await a.ref.delete();
  const n = (await db.collection(`institutions/${institutionId}/inscriptions`).where('statut', '==', 'active').count().get()).data().count;
  await db.doc(`institutions/${institutionId}/compteurs/effectifs`).set({ etudiants: n }, { merge: true });
  await racine.set({ statut: 'annulee', le: Timestamp.now() }, { merge: true });
  return bilan;
}

/** Remet les anciennes données d'une sauvegarde contrôlée, sans rien écraser. */
export async function restaurer({ db, seau }, dossier) {
  const s = controlerSauvegarde(dossier);
  const decoder = (v) => {
    if (Array.isArray(v)) return v.map(decoder);
    if (v && typeof v === 'object') {
      if (v.$t) return new Timestamp(...v.$t);
      if (v.$ref) return db.doc(v.$ref);
      if (v.$geo) return new GeoPoint(...v.$geo);
      if (v.$oct) return Buffer.from(v.$oct, 'base64');
      return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, decoder(x)]));
    }
    return v;
  };
  let remis = 0;
  for (const l of parLots(Object.entries(s.documents), LOT)) {
    const actuels = await db.getAll(...l.map(([p]) => db.doc(p)));
    const lot = db.batch();
    l.forEach(([p, d], i) => { if (!actuels[i].exists) { lot.create(db.doc(p), decoder(d)); remis++; } });
    await lot.commit();
  }
  for (const f of s.fichiers) {
    if ((await seau.file(f.nom).exists())[0]) continue;
    await seau.file(f.nom).save(readFileSync(join(dossier, 'fichiers', f.local)), { contentType: f.type, resumable: false });
    remis++;
  }
  return { remis };
}

/** Ferme l'ancienne application, seulement si le rapprochement est exact. */
export async function transition(ctx, institutionId, fermes) {
  if (fermes) {
    const v = await verifier(ctx, institutionId);
    if (!v.ok) throw new Error(`Rapprochement incomplet, les anciens accès restent ouverts :\n${v.ecarts.join('\n')}`);
  }
  await ctx.db.doc('plateforme/v1/parametres/transition').set({ anciensAcces: fermes ? 'fermes' : 'ouverts', le: Timestamp.now() });
  return { anciensAcces: fermes ? 'fermes' : 'ouverts' };
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [action, ...args] = process.argv.slice(2);
  const lire = (n) => { const i = args.indexOf(`--${n}`); return i < 0 ? undefined : args[i + 1]; };
  const projet = lire('projet'), inst = lire('institution'), dossier = lire('sauvegarde');
  const actions = {
    inventaire: (c) => inventaire(c), simuler: (c) => simuler(c, inst), appliquer: (c) => appliquer(c, inst, dossier), verifier: (c) => verifier(c, inst),
    annuler: (c) => annuler(c, inst), restaurer: (c) => restaurer(c, dossier), fermer: (c) => transition(c, inst, true), rouvrir: (c) => transition(c, inst, false),
  };
  const manque = !projet || !actions[action] || (!['inventaire', 'restaurer'].includes(action) && !inst) || (['appliquer', 'restaurer'].includes(action) && !dossier);
  if (manque) {
    console.error(`Usage : ${Object.keys(actions).join(' | ')} --projet P [--institution ID] [--sauvegarde dossier]`);
    process.exit(2);
  }
  try {
    const ctx = ouvrir(projet);
    console.log(JSON.stringify(await actions[action](ctx), null, 2));
    await ctx.fermer();
  } catch (e) {
    console.error(e.message);
    process.exit(1);
  }
}
