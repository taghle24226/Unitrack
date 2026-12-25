import { DocumentData, DocumentSnapshot, FieldValue, Query, Transaction } from 'firebase-admin/firestore';
import { montantValide } from '../facturation/argent';
import { verifierPromo } from '../etablissement';
import { NouvelEtudiant, anneeUniversitaire, ciblesDe, inscrire, promoDe } from '../etablissement/inscriptions';
import {
  Action, Ctx, Donnees, booleen, choix, code, dans, date, db, email, empreinte, id, journalLocal, limiter, objets, pf,
  refus, reserver, texte, textes, transaction, ts, verifierCampus, serialiser,
} from '../noyau';
import { indexer } from '../noyau/recherche';

const col = (ctx: Ctx, n: string) => dans(ctx.institutionId, n);

// ── Import ───────────────────────────────────────────────────────────────────

interface Analyse { valides: (NouvelEtudiant & { ligne: number })[]; erreurs: { ligne: number; message: string; cle: string }[] }

/** Mêmes contrôles pour l'aperçu et pour l'import. */
async function analyser(ctx: Ctx, lignes: Donnees[]): Promise<Analyse> {
  const filieres = new Map((await col(ctx, 'filieres').where('active', '==', true).get()).docs.map((f) => [f.id, f.data()]));
  const vus = new Set<string>();
  const r: Analyse = { valides: [], erreurs: [] };
  for (const [i, l] of lignes.entries()) {
    const ligne = typeof l.ligne === 'number' ? l.ligne : i + 2;
    const erreur = (cle: string, message: string) => r.erreurs.push({ ligne, message, cle });
    try {
      const e = {
        prenom: texte(l, 'prenom', { max: 100 }), nom: texte(l, 'nom', { max: 100 }), email: email(l),
        matricule: l.matricule ? id(l, 'matricule') : '', filiere: texte(l, 'filiere', { max: 12 }).toUpperCase(),
        niveau: texte(l, 'niveau', { max: 6 }).toUpperCase(), groupe: texte(l, 'groupe', { max: 40, facultatif: true }), campusId: '', ligne,
      };
      const f = filieres.get(e.filiere);
      if (!f || !f.niveaux.includes(e.niveau)) { erreur('promotion', `Promotion inconnue : ${e.filiere} ${e.niveau}`); continue; }
      e.campusId = f.campusId ?? '';
      verifierCampus(ctx, e.campusId);
      if (vus.has(e.email) || (e.matricule && vus.has(e.matricule))) { erreur('doublon', 'Email ou matricule en double dans le fichier'); continue; }
      vus.add(e.email);
      if (e.matricule) vus.add(e.matricule);
      r.valides.push(e);
    } catch (x) {
      erreur('invalide', x instanceof Error ? x.message : 'Ligne invalide');
    }
  }
  if (r.valides.length) {
    const cles = await db.getAll(...r.valides.map((e) => col(ctx, 'cles_etudiants').doc(empreinte(e.email))));
    const matricules = await db.getAll(...r.valides.map((e) => col(ctx, 'inscriptions').doc(e.matricule || '_')));
    r.valides = r.valides.filter((e, i) => {
      if (!cles[i].exists && !(e.matricule && matricules[i].exists)) return true;
      r.erreurs.push({ ligne: e.ligne, cle: 'deja-inscrit', message: 'Déjà inscrit dans l\'établissement' });
      return false;
    });
  }
  return r;
}

const importer: Action = {
  acces: { etablissement: 'etudiants.gerer' },
  async faire(ctx, d) {
    const a = await analyser(ctx, objets(d, 'lignes', 200));
    const effectif = ((await col(ctx, 'compteurs').doc('effectifs').get()).get('etudiants') as number | undefined) ?? 0;
    const quota = ctx.institution.quotas?.etudiants ?? null;
    const bilan = { erreurs: a.erreurs.sort((x, y) => x.ligne - y.ligne), valides: a.valides.length, effectif, quota, depasse: quota !== null && effectif + a.valides.length > quota };
    if (booleen(d, 'simulation', true) || !a.valides.length) return { ...bilan, importes: 0 };
    await transaction(async (tx) => {
      await inscrire(tx, ctx, a.valides.map(({ ligne: _, ...e }) => e));
      journalLocal(tx, ctx, 'etudiants.import', ctx.institutionId, { importes: a.valides.length, erreurs: a.erreurs.length });
    });
    return { ...bilan, importes: a.valides.length };
  },
};

// ── Parcours administratif ───────────────────────────────────────────────────

async function lireInscription(tx: Transaction, ctx: Ctx, matricule: string): Promise<DocumentSnapshot> {
  const i = await tx.get(col(ctx, 'inscriptions').doc(matricule));
  if (!i.exists) throw refus('introuvable', 'Étudiant introuvable.', 'not-found');
  verifierCampus(ctx, i.get('campusId'));
  return i;
}

/** Réinscription, redoublement ou transfert : l'historique garde tout. */
const orienter: Action = {
  acces: { etablissement: 'etudiants.gerer' },
  async faire(ctx, d) {
    const f = texte(d, 'filiere', { max: 12 }), n = texte(d, 'niveau', { max: 6 });
    const nature = choix(d, 'nature', ['reinscription', 'redoublement', 'transfert'] as const);
    const offre = await verifierPromo(ctx.institutionId, f, n);
    verifierCampus(ctx, offre.campusId);
    const groupe = texte(d, 'groupe', { max: 40, facultatif: true });
    const annee = texte(d, 'annee', { max: 9, facultatif: true }) || anneeUniversitaire(ctx);
    if (!/^\d{4}-\d{4}$/.test(annee)) throw refus('annee', 'Année attendue au format 2026-2027.', 'invalid-argument');
    await transaction(async (tx) => {
      const i = await lireInscription(tx, ctx, id(d, 'matricule'));
      if (i.get('statut') !== 'active') throw refus('sortie', 'Cet étudiant a quitté l\'établissement.');
      const m = i.get('uid') ? await tx.get(col(ctx, 'members').doc(i.get('uid'))) : null;
      const promoId = promoDe(f, n);
      tx.update(i.ref, {
        filiere: f, niveau: n, promoId, groupe, annee, campusId: offre.campusId ?? '',
        parcours: FieldValue.arrayUnion({ annee, promoId, groupe, le: ts(ctx.maintenant), motif: nature }),
      });
      if (m?.exists) tx.update(m.ref, { filiere: f, niveau: n, promoId, groupe, campusId: offre.campusId ?? '', cibles: ciblesDe(promoId, m.get('classes') ?? []) });
      journalLocal(tx, ctx, `etudiant.${nature}`, i.id, { avant: i.get('promoId'), apres: promoId, annee });
    });
  },
};

/** Libère une place du quota. Notes, résultats et documents sont conservés. */
const sortir: Action = {
  acces: { etablissement: 'etudiants.gerer' },
  async faire(ctx, d) {
    const motif = texte(d, 'motif', { max: 300 });
    await transaction(async (tx) => {
      const i = await lireInscription(tx, ctx, id(d, 'matricule'));
      if (i.get('statut') !== 'active') return;
      const effectifs = await tx.get(col(ctx, 'compteurs').doc('effectifs'));
      tx.update(i.ref, { statut: 'sortie', sortieLe: ts(ctx.maintenant), sortieMotif: motif });
      tx.set(effectifs.ref, { etudiants: Math.max(0, (effectifs.get('etudiants') ?? 0) - 1) }, { merge: true });
      if (i.get('uid')) tx.update(col(ctx, 'members').doc(i.get('uid')), { statut: 'parti' });
      journalLocal(tx, ctx, 'etudiant.sortie', i.id, { motif });
    });
  },
};

// ── Candidatures ─────────────────────────────────────────────────────────────

const candidater: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const adresse = email(d);
    await limiter(`candidature:${adresse}`, 5, 24 * 60, ctx.maintenant);
    await limiter(`candidature-origine:${ctx.origine}`, 40, 60, ctx.maintenant);
    const c = texte(d, 'code', { max: 20 }).toUpperCase();
    const lien = /^[A-Z0-9]+$/.test(c) ? await pf('codes').doc(c).get() : null;
    if (!lien?.exists) throw refus('code-etablissement', 'Aucun établissement ouvert ne correspond à ce code.', 'not-found');
    const inst = lien.get('institutionId') as string;
    const f = texte(d, 'filiere', { max: 12 }), n = texte(d, 'niveau', { max: 6 });
    await verifierPromo(inst, f, n);
    const ref = dans(inst, 'candidatures').doc(empreinte(`${adresse}:${f}:${n}`).slice(0, 32));
    if ((await ref.get()).exists) throw refus('candidature', 'Une candidature existe déjà pour cette formation.', 'already-exists');
    await ref.create(indexer('candidatures', { prenom: texte(d, 'prenom', { max: 100 }), nom: texte(d, 'nom', { max: 100 }), email: adresse, telephone: texte(d, 'telephone', { max: 30, facultatif: true }), filiere: f, niveau: n, message: texte(d, 'message', { max: 2000, facultatif: true }), statut: 'deposee', deposeeLe: ts(ctx.maintenant) }));
    return { numero: ref.id.slice(0, 8).toUpperCase() };
  },
};

const statuer: Action = {
  acces: { etablissement: 'admissions.gerer' },
  async faire(ctx, d) {
    const decision = choix(d, 'decision', ['admise', 'refusee', 'complement'] as const);
    const motif = texte(d, 'motif', { max: 1000, facultatif: decision === 'admise' });
    return transaction(async (tx) => {
      const c = await tx.get(col(ctx, 'candidatures').doc(id(d, 'candidatureId')));
      if (!['deposee', 'complement'].includes(c.get('statut'))) throw refus('candidature-close', 'Cette candidature a déjà une décision.');
      let matricule = '';
      if (decision === 'admise') {
        const offre = await verifierPromo(ctx.institutionId, c.get('filiere'), c.get('niveau'));
        verifierCampus(ctx, offre.campusId);
        const [e] = await inscrire(tx, ctx, [{ prenom: c.get('prenom'), nom: c.get('nom'), email: c.get('email'), matricule: '', filiere: c.get('filiere'), niveau: c.get('niveau'), groupe: '', campusId: offre.campusId ?? '' }]);
        matricule = e.matricule;
      }
      tx.update(c.ref, { statut: decision, motif, matricule, decideeLe: ts(ctx.maintenant), decideePar: ctx.uid });
      journalLocal(tx, ctx, `candidature.${decision}`, c.id, { motif });
      return { matricule };
    });
  },
};

// ── Documents vérifiables ────────────────────────────────────────────────────

const emettreDocument: Action = {
  acces: { etablissement: 'documents.emettre' },
  async faire(ctx, d) {
    const type = choix(d, 'type', ['certificat', 'attestation', 'carte'] as const);
    return transaction(async (tx) => {
      const i = await lireInscription(tx, ctx, id(d, 'matricule'));
      if (type !== 'attestation' && i.get('statut') !== 'active') throw refus('sortie', 'Cet étudiant a quitté l\'établissement.');
      const num = await reserver(tx, col(ctx, 'compteurs'), type === 'certificat' ? 'CS' : type === 'carte' ? 'CE' : 'AT', Number(anneeUniversitaire(ctx).slice(0, 4)));
      const verification = code(12), ref = col(ctx, 'documents').doc();
      const contenu = {
        type, numero: num.numeros[0], matricule: i.id, etudiantId: i.get('uid'), prenom: i.get('prenom'), nom: i.get('nom'), promoId: i.get('promoId'),
        annee: i.get('annee'), etablissement: ctx.institution.nom, emisLe: ts(ctx.maintenant), emisPar: ctx.uid, verification, statut: 'valide',
      };
      tx.create(ref, indexer('documents', contenu));
      num.valider();
      // La page publique ne montre qu'assez pour comparer avec le papier.
      tx.create(pf('verifications').doc(verification), {
        institutionId: ctx.institutionId, documentId: ref.id, etablissement: ctx.institution.nom, type, numero: contenu.numero, annee: contenu.annee,
        titulaire: `${String(i.get('prenom')).slice(0, 1)}. ${i.get('nom')}`, emisLe: contenu.emisLe, statut: 'valide',
      });
      journalLocal(tx, ctx, 'document.emission', ref.id, { type, numero: contenu.numero });
      return { documentId: ref.id, ...(serialiser(contenu) as object) };
    });
  },
};

const annulerDocument: Action = {
  acces: { etablissement: 'documents.emettre' },
  async faire(ctx, d) {
    const motif = texte(d, 'motif', { max: 300 });
    await transaction(async (tx) => {
      const x = await tx.get(col(ctx, 'documents').doc(id(d, 'documentId')));
      if (!x.exists) throw refus('introuvable', 'Document introuvable.', 'not-found');
      tx.update(x.ref, { statut: 'annule', motif });
      tx.update(pf('verifications').doc(x.get('verification')), { statut: 'annule' });
      journalLocal(tx, ctx, 'document.annulation', x.id, { motif });
    });
  },
};

const verifier: Action = {
  acces: 'public',
  async faire(ctx, d) {
    await limiter(`verification:${ctx.origine}`, 30, 10, ctx.maintenant);
    const v = await pf('verifications').doc(id(d, 'code').toUpperCase()).get();
    if (!v.exists) throw refus('verification', 'Aucun document ne correspond à ce code.', 'not-found');
    const { etablissement, type, numero, annee, titulaire, emisLe, statut } = v.data()!;
    return serialiser({ etablissement, type, numero, annee, titulaire, emisLe, statut });
  },
};

// ── Réclamations ─────────────────────────────────────────────────────────────

const reclamer: Action = {
  acces: { etablissement: 'reclamations.deposer' },
  async faire(ctx, d) {
    await limiter(`reclamation:${ctx.institutionId}:${ctx.uid}`, 10, 24 * 60, ctx.maintenant);
    const ref = await col(ctx, 'reclamations').add(indexer('reclamations', {
      etudiantId: ctx.uid, etudiantNom: `${ctx.membre.prenom} ${ctx.membre.nom}`.trim(), campusId: ctx.membre.campusId ?? '', promoId: ctx.membre.promoId ?? '',
      objet: choix(d, 'objet', ['note', 'resultat', 'absence', 'document', 'autre'] as const), reference: texte(d, 'reference', { max: 200, facultatif: true }),
      texte: texte(d, 'texte', { max: 3000 }), statut: 'ouverte', reponse: '', deposeeLe: ts(ctx.maintenant),
    }));
    return { reclamationId: ref.id };
  },
};

/** La réponse ne modifie aucune note : une rectification suit sa procédure. */
const traiterReclamation: Action = {
  acces: { etablissement: 'reclamations.traiter' },
  async faire(ctx, d) {
    await transaction(async (tx) => {
      const r = await tx.get(col(ctx, 'reclamations').doc(id(d, 'reclamationId')));
      if (!r.exists) throw refus('introuvable', 'Réclamation introuvable.', 'not-found');
      verifierCampus(ctx, r.get('campusId'));
      if (r.get('statut') !== 'ouverte') throw refus('reclamation-close', 'Cette réclamation est déjà traitée.');
      tx.update(r.ref, { statut: choix(d, 'statut', ['acceptee', 'rejetee'] as const), reponse: texte(d, 'reponse', { max: 3000 }), traiteeLe: ts(ctx.maintenant), traiteePar: ctx.uid });
      journalLocal(tx, ctx, 'reclamation.reponse', r.id);
    });
  },
};

// ── Frais de scolarité ───────────────────────────────────────────────────────
//
// Module facultatif de l'établissement. UniTrack n'encaisse rien, ne prélève
// aucune commission et n'y propose aucun paiement en ligne : l'agent constate
// ici ce que l'établissement a reçu à sa caisse ou sur son compte.

const exigerFrais = (ctx: Ctx) => {
  if (ctx.institution.fraisActifs !== true) throw refus('module', 'La gestion des frais n\'est pas activée dans cet établissement.');
};
const montant = (d: Donnees, champ: string) => {
  const v = d[champ];
  if (!montantValide(v) || v < 1) throw refus('montant', 'Montant invalide : un entier en plus petite unité est attendu.', 'invalid-argument');
  return v;
};
const statutFrais = (total: number, remise: number, paye: number) => (paye >= total - remise ? 'solde' : paye > 0 ? 'partiel' : 'du');

/**
 * Un échéancier par étudiant. Les étudiants sont ceux de la liste, ou tous les
 * inscrits d'une promotion : le serveur les parcourt alors par lots. Chaque
 * échéancier porte la clé de la demande : la rejouer après une coupure
 * complète ce qui manque, sans rien créer deux fois.
 */
const creerFrais: Action = {
  acces: { etablissement: 'finances.gerer' },
  async faire(ctx, d) {
    exigerFrais(ctx);
    const libelle = texte(d, 'libelle', { max: 120 }), cle = id(d, 'cle');
    const echeances = objets(d, 'echeances', 24).map((e) => ({ date: ts(date(e, 'date')), montant: montant(e, 'montant') }));
    const promoId = texte(d, 'promoId', { max: 40, facultatif: true });
    const matricules = promoId ? [] : textes(d, 'matricules', 400);
    if (!echeances.length || (!promoId && !matricules.length)) throw refus('echeances', 'Indiquez des étudiants et au moins une échéance.', 'invalid-argument');
    const total = echeances.reduce((s, e) => s + e.montant, 0);

    const creerLot = (lot: string[]) => transaction(async (tx) => {
      const lus = await tx.getAll(...lot.map((m) => col(ctx, 'inscriptions').doc(id({ m }, 'm'))));
      const deja = await tx.getAll(...lot.map((m) => col(ctx, 'frais').doc(`${cle}_${m}`)));
      let crees = 0;
      lus.forEach((i, n) => {
        if (!i.exists) throw refus('introuvable', 'Étudiant introuvable.', 'not-found');
        verifierCampus(ctx, i.get('campusId'));
        if (deja[n].exists) return;
        tx.create(deja[n].ref, indexer('frais', {
          matricule: i.id, etudiantId: i.get('uid'), nom: `${i.get('prenom')} ${i.get('nom')}`, campusId: i.get('campusId') ?? '', promoId: i.get('promoId'), annee: i.get('annee'),
          libelle, devise: ctx.institution.devise, echeances, total, remise: 0, remises: [], paye: 0, solde: total, statut: 'du', creeLe: ts(ctx.maintenant),
        }));
        crees++;
      });
      if (crees) journalLocal(tx, ctx, 'frais.creation', cle, { crees, total });
      return crees;
    });
    if (!promoId) return { crees: await creerLot(matricules) };

    const groupe = texte(d, 'groupe', { max: 40, facultatif: true });
    let vises: Query = col(ctx, 'inscriptions').where('promoId', '==', promoId).where('statut', '==', 'active');
    if (groupe) vises = vises.where('groupe', '==', groupe);
    if (ctx.membre.campus?.length) vises = vises.where('campusId', 'in', ctx.membre.campus);
    let crees = 0, vus = 0;
    for (let suite: DocumentSnapshot | null = null; ;) {
      const page = await (suite ? vises.startAfter(suite) : vises).limit(150).get();
      if (page.empty) break;
      vus += page.size;
      crees += await creerLot(page.docs.map((i) => i.id));
      suite = page.docs[page.size - 1];
    }
    if (!vus) throw refus('echeances', 'Aucun étudiant inscrit dans cette promotion.', 'invalid-argument');
    return { crees };
  },
};

async function lireFrais(tx: Transaction, ctx: Ctx, fraisId: string) {
  const f = await tx.get(col(ctx, 'frais').doc(fraisId));
  if (!f.exists) throw refus('introuvable', 'Échéancier introuvable.', 'not-found');
  verifierCampus(ctx, f.get('campusId'));
  return f;
}
const majFrais = (f: DocumentData, delta: { paye?: number; remise?: number }) => {
  const paye = f.paye + (delta.paye ?? 0), remise = f.remise + (delta.remise ?? 0);
  return { paye, remise, solde: f.total - remise - paye, statut: statutFrais(f.total, remise, paye) };
};

const remiseFrais: Action = {
  acces: { etablissement: 'finances.gerer' }, recente: true,
  async faire(ctx, d) {
    exigerFrais(ctx);
    const m = montant(d, 'montant'), nature = choix(d, 'nature', ['bourse', 'remise'] as const), motif = texte(d, 'motif', { max: 300 });
    await transaction(async (tx) => {
      const f = await lireFrais(tx, ctx, id(d, 'fraisId'));
      if (m > f.get('solde')) throw refus('montant', 'La remise dépasse le solde.');
      tx.update(f.ref, { ...majFrais(f.data()!, { remise: m }), remises: FieldValue.arrayUnion({ nature, motif, montant: m, par: ctx.uid, le: ts(ctx.maintenant) }) });
      journalLocal(tx, ctx, `frais.${nature}`, f.id, { montant: m, motif });
    });
  },
};

const jourLocal = (ctx: Ctx, a = ctx.maintenant) => new Intl.DateTimeFormat('en-CA', { timeZone: ctx.institution.calendrier?.fuseau ?? 'Africa/Nouakchott' }).format(a);

const encaisserFrais: Action = {
  acces: { etablissement: 'finances.gerer' },
  async faire(ctx, d) {
    exigerFrais(ctx);
    const m = montant(d, 'montant'), jour = jourLocal(ctx);
    return transaction(async (tx) => {
      const ref = col(ctx, 'encaissements').doc(id(d, 'cle'));
      const deja = await tx.get(ref);
      if (deja.exists) return { recu: deja.get('recu') };
      if ((await tx.get(col(ctx, 'clotures').doc(jour))).exists) throw refus('cloture', 'La caisse du jour est clôturée.');
      const f = await lireFrais(tx, ctx, id(d, 'fraisId'));
      if (m > f.get('solde')) throw refus('montant', 'Le montant dépasse le solde de l\'étudiant.');
      const num = await reserver(tx, col(ctx, 'compteurs'), 'RS', Number(jour.slice(0, 4)));
      tx.create(ref, indexer('encaissements', {
        fraisId: f.id, matricule: f.get('matricule'), etudiantId: f.get('etudiantId'), nom: f.get('nom'), campusId: f.get('campusId'), libelle: f.get('libelle'),
        montant: m, devise: f.get('devise'), moyen: choix(d, 'moyen', ['especes', 'virement', 'cheque'] as const), reference: texte(d, 'reference', { max: 80, facultatif: true }),
        recu: num.numeros[0], jour, statut: 'valide', le: ts(ctx.maintenant), par: ctx.uid,
      }));
      num.valider();
      tx.update(f.ref, majFrais(f.data()!, { paye: m }));
      journalLocal(tx, ctx, 'frais.encaissement', ref.id, { montant: m, recu: num.numeros[0] });
      return { recu: num.numeros[0], solde: f.get('solde') - m };
    });
  },
};

const annulerEncaissement: Action = {
  acces: { etablissement: 'finances.gerer' }, recente: true,
  async faire(ctx, d) {
    exigerFrais(ctx);
    const motif = texte(d, 'motif', { max: 300 });
    await transaction(async (tx) => {
      const e = await tx.get(col(ctx, 'encaissements').doc(id(d, 'encaissementId')));
      if (e.get('statut') !== 'valide') throw refus('encaissement-clos', 'Cet encaissement est déjà annulé.');
      if ((await tx.get(col(ctx, 'clotures').doc(e.get('jour')))).exists) throw refus('cloture', 'La caisse de ce jour est clôturée.');
      const f = await lireFrais(tx, ctx, e.get('fraisId'));
      tx.update(e.ref, { statut: 'annule', motif, annuleLe: ts(ctx.maintenant), annulePar: ctx.uid });
      tx.update(f.ref, majFrais(f.data()!, { paye: -e.get('montant') }));
      journalLocal(tx, ctx, 'frais.annulation', e.id, { motif });
    });
  },
};

const cloturer: Action = {
  acces: { etablissement: 'finances.gerer' }, recente: true,
  async faire(ctx, d) {
    exigerFrais(ctx);
    if (ctx.membre.campus?.length) throw refus('campus', 'La clôture porte sur tout l\'établissement.', 'permission-denied');
    const jour = texte(d, 'jour', { max: 10 });
    if (!/^\d{4}-\d{2}-\d{2}$/.test(jour) || jour > jourLocal(ctx)) throw refus('date', 'Date invalide.', 'invalid-argument');
    return transaction(async (tx) => {
      const ref = col(ctx, 'clotures').doc(jour);
      if ((await tx.get(ref)).exists) throw refus('cloture', 'Cette journée est déjà clôturée.', 'already-exists');
      const s = await tx.get(col(ctx, 'encaissements').where('jour', '==', jour).where('statut', '==', 'valide'));
      const total = s.docs.reduce((n, e) => n + e.get('montant'), 0);
      tx.create(ref, { jour, total, nombre: s.size, devise: ctx.institution.devise, le: ts(ctx.maintenant), par: ctx.uid });
      journalLocal(tx, ctx, 'frais.cloture', jour, { total, nombre: s.size });
      return { total, nombre: s.size };
    });
  },
};

// ── Rapport ──────────────────────────────────────────────────────────────────

/**
 * Chiffres d'une année, par promotion, sans aucun nom : la direction suit
 * l'établissement sans ouvrir de dossier. Les montants demandent leur droit.
 */
const rapport: Action = {
  acces: { etablissement: 'rapports.lire' },
  async faire(ctx, d) {
    const annee = texte(d, 'annee', { max: 9, facultatif: true }) || anneeUniversitaire(ctx);
    if (!/^\d{4}-\d{4}$/.test(annee)) throw refus('annee', 'Année invalide.', 'invalid-argument');
    const campusId = texte(d, 'campusId', { max: 128, facultatif: true }), filiere = texte(d, 'filiere', { max: 12, facultatif: true }).toUpperCase();
    if (campusId) verifierCampus(ctx, campusId);
    const permis = (c: string) => (campusId ? c === campusId : !ctx.membre.campus?.length || ctx.membre.campus.includes(c));

    const promos = new Map<string, { etudiants: number; absences: number; justifiees: number; publies: number; admis: number }>();
    const ligne = (p: string) => {
      if (!promos.has(p)) promos.set(p, { etudiants: 0, absences: 0, justifiees: 0, publies: 0, admis: 0 });
      return promos.get(p)!;
    };
    const promoDeLEtudiant = new Map<string, string>();
    const matricules = new Set<string>();
    for (const i of (await col(ctx, 'inscriptions').get()).docs) {
      // La promotion de l'année demandée, pas celle d'aujourd'hui.
      const etape = [...(i.get('parcours') ?? [])].reverse().find((e: DocumentData) => e.annee === annee) as DocumentData | undefined;
      if (!etape || !permis(i.get('campusId') ?? '') || (filiere && etape.promoId.split('_')[0] !== filiere)) continue;
      ligne(etape.promoId).etudiants++;
      matricules.add(i.id);
      if (i.get('uid')) promoDeLEtudiant.set(i.get('uid'), etape.promoId);
    }

    const [mois, jour] = ((ctx.institution.calendrier?.debutAnnee ?? '09-01') as string).split('-').map(Number);
    const debut = (a: string) => ts(new Date(Date.UTC(Number(a), mois - 1, jour)));
    const [absences, resultats] = await Promise.all([
      col(ctx, 'absences').where('date', '>=', debut(annee.slice(0, 4))).where('date', '<', debut(annee.slice(5))).select('etudiantId', 'justifiee').get(),
      col(ctx, 'resultats').where('anneeUniv', '==', annee).where('publie', '==', true).select('etudiantId', 'statut', 'semestre').get(),
    ]);
    for (const a of absences.docs) {
      const p = promoDeLEtudiant.get(a.get('etudiantId'));
      if (!p) continue;
      ligne(p).absences++;
      if (a.get('justifiee')) ligne(p).justifiees++;
    }
    for (const r of resultats.docs) {
      const p = promoDeLEtudiant.get(r.get('etudiantId'));
      if (!p) continue;
      ligne(p).publies++;
      if (r.get('statut') === 'Admis') ligne(p).admis++;
    }

    let finances: DocumentData | null = null;
    if (ctx.droits.has('finances.lire') && ctx.institution.fraisActifs) {
      finances = { total: 0, remise: 0, paye: 0, solde: 0, devise: ctx.institution.devise };
      for (const f of (await col(ctx, 'frais').where('annee', '==', annee).get()).docs) {
        if (matricules.has(f.get('matricule'))) for (const c of ['total', 'remise', 'paye', 'solde']) finances[c] += f.get(c);
      }
    }
    return { annee, promos: [...promos].map(([promoId, v]) => ({ promoId, ...v })).sort((a, b) => a.promoId.localeCompare(b.promoId)), finances };
  },
};

export const actions: Record<string, Action> = {
  'rapports.lire': rapport,
  'etudiants.importer': importer, 'etudiant.orienter': orienter, 'etudiant.sortir': sortir,
  'public.candidature': candidater, 'candidature.statuer': statuer,
  'document.emettre': emettreDocument, 'document.annuler': annulerDocument, 'public.verification': verifier,
  'reclamation.deposer': reclamer, 'reclamation.traiter': traiterReclamation,
  'frais.creer': creerFrais, 'frais.remise': remiseFrais, 'frais.encaisser': encaisserFrais, 'frais.annuler': annulerEncaissement, 'frais.cloturer': cloturer,
};
