import { DocumentData, FieldValue, Transaction } from 'firebase-admin/firestore';
import {
  Action, Ctx, booleen, choix, db, entier, etab, fuseau, id, limiter, plusJours, refus, serialiser, texte, textes, transaction, ts, versDate,
} from '../noyau';
import { deposer } from '../noyau/file';
import { libresApres } from './agenda';
import { segments } from './creneaux';
import { clesEnseignant } from './correspondance';
import {
  config, court, enseignant, idDe, lireCle, lireDisciplines, lireEcheance, lireLangues, lireModalites, lireNiveaux, lirePeriode, passe, rs,
} from './modele';

// Profil professionnel et disponibilités. L'enseignant décide de tout : être
// visible, être alerté et partager un document sont trois accords distincts.

/** Ouvre l'espace de l'enseignant sans rien publier ni rien accorder. */
const ouvrir: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: {} },
  async faire(ctx) {
    const { chez } = await enseignant(ctx);
    const ref = rs('profils').doc(ctx.uid);
    await transaction(async (tx) => {
      const p = await tx.get(ref);
      const u = await tx.get(db.collection('users').doc(ctx.uid));
      if (p.exists) { if (p.get('verifie') !== true) tx.update(ref, { verifie: true }); return; }
      tx.create(ref, {
        uid: ctx.uid, nom: `${u.get('prenom') ?? ''} ${u.get('nom') ?? ''}`.trim(), presentation: '', disciplines: [], cles: [], matieres: [], niveaux: [],
        ville: '', villes: [], modalites: [], langues: [], hebdoMax: 0, trajetMinutes: 0, fuseau: 'Africa/Nouakchott', verifie: true,
        alertes: false, mode: 'immediat', accuses: false, favori: false, exclus: [], creeLe: ts(ctx.maintenant), majLe: ts(ctx.maintenant),
      });
    });
    return { etablissements: chez.length };
  },
};

const enregistrerProfil: Action = {
  acces: 'connecte',
  contrat: {
    version: 1, repetition: 'identique', entree: {
      disciplines: 'textes?', matieres: 'textes?', niveaux: 'textes?', ville: 'texte?', villes: 'textes?', modalites: 'textes?', langues: 'textes?', presentation: 'texte?',
      hebdoMax: 'entier?', trajetMinutes: 'entier?', fuseau: 'texte?', alertes: 'booleen?', mode: 'texte?', accuses: 'booleen?', favori: 'booleen?', exclus: 'textes?',
    },
  },
  async faire(ctx, d) {
    await enseignant(ctx);
    const alertes = booleen(d, 'alertes');
    const disciplines = alertes || textes(d, 'disciplines').length ? lireDisciplines(d, 12) : [];
    await rs('profils').doc(ctx.uid).update({
      disciplines, cles: clesEnseignant(disciplines), matieres: textes(d, 'matieres', 20), niveaux: lireNiveaux(d), ville: court(d, 'ville', 80), villes: textes(d, 'villes', 10),
      modalites: lireModalites(d), langues: lireLangues(d), presentation: court(d, 'presentation', 600), hebdoMax: entier(d, 'hebdoMax', 0, 3600, 0),
      trajetMinutes: entier(d, 'trajetMinutes', 0, 240, 0), fuseau: fuseau(d), alertes, mode: choix(d, 'mode', ['immediat', 'resume'] as const, 'immediat'),
      accuses: booleen(d, 'accuses'), favori: booleen(d, 'favori'), exclus: textes(d, 'exclus', 100), majLe: ts(ctx.maintenant),
    });
  },
};

// ── Disponibilités ───────────────────────────────────────────────────────────

/** Établissements qui recrutent. Ceux de l'enseignant sont signalés comme tels. */
export async function partenaires() {
  const s = await db.collection('institutions').where('recrutement.actif', '==', true).limit(500).get();
  return s.docs.filter((x) => x.get('acces') === 'complet').map((x) => ({ id: x.id, nom: (x.get('nom') ?? '') as string, ville: (x.get('ville') ?? '') as string }));
}
/**
 * « Tous » veut dire tous les autres : ses propres employeurs ne sont prévenus
 * que s'il les choisit un par un.
 */
export const estDestinataire = (inst: string, x: DocumentData, chez: string[]) => !(x.exclus as string[]).includes(inst)
  && (x.cible === 'choisis' ? (x.institutions as string[]).includes(inst) : !chez.includes(inst));

const lireDisponibilite = (d: Parameters<Action['faire']>[1]) => {
  const cible = choix(d, 'cible', ['tous', 'choisis'] as const, 'tous');
  const institutions = textes(d, 'institutions', 100);
  if (cible === 'choisis' && !institutions.length) throw refus('destinataires', 'Choisissez au moins un établissement.', 'invalid-argument');
  return {
    ...lirePeriode(d), disciplines: lireDisciplines(d, 8), matieres: textes(d, 'matieres', 20), niveaux: lireNiveaux(d), ville: court(d, 'ville', 80),
    modalites: lireModalites(d), langues: lireLangues(d), presentation: court(d, 'presentation', 600), hebdoMax: entier(d, 'hebdoMax', 0, 3600, 0),
    masquerOrigine: booleen(d, 'masquerOrigine', true), cible, institutions: cible === 'choisis' ? institutions : [], exclus: textes(d, 'exclus', 100), fuseau: fuseau(d),
  };
};
const ENTREE = {
  disciplines: 'textes', matieres: 'textes?', niveaux: 'textes?', ville: 'texte?', modalites: 'textes?', langues: 'textes?', presentation: 'texte?', hebdoMax: 'entier?',
  masquerOrigine: 'booleen?', cible: 'texte?', institutions: 'textes?', exclus: 'textes?', fuseau: 'texte?', du: 'texte', au: 'texte', plages: 'objets', exceptions: 'textes?',
} as const;

const apercu: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: { cible: 'texte?', institutions: 'textes?', exclus: 'textes?' } },
  async faire(ctx, d) {
    const { chez } = await enseignant(ctx);
    const x = { cible: choix(d, 'cible', ['tous', 'choisis'] as const, 'tous'), institutions: textes(d, 'institutions', 100), exclus: textes(d, 'exclus', 100) };
    return { etablissements: (await partenaires()).map((p) => ({ ...p, chezMoi: chez.includes(p.id), prevenu: estDestinataire(p.id, x, chez) })) };
  },
};

const engagementsDe = (tx: Transaction, uid: string) => tx.get(rs('engagements').where('uid', '==', uid));
export const annoncerDispo = (tx: Transaction, dispoId: string, version: number, maintenant: Date) =>
  deposer(tx, 'reseau.disponibilite', `${dispoId}:${version}`, { id: dispoId, version }, maintenant);

/** Crée ou modifie. Une fiche publiée est corrigée partout où elle est visible. */
const enregistrer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'cle', entree: { ...ENTREE, id: 'texte?', cle: 'texte?' } },
  async faire(ctx, d) {
    await enseignant(ctx);
    const saisie = lireDisponibilite(d);
    const ref = rs('disponibilites').doc(d.id ? id(d, 'id') : idDe('dispo', ctx.uid, lireCle(d)));
    return transaction(async (tx) => {
      const [avant, engagements] = await Promise.all([tx.get(ref), engagementsDe(tx, ctx.uid)]);
      if (avant.exists ? avant.get('uid') !== ctx.uid : !!d.id) throw refus('introuvable', 'Cette disponibilité n\'existe plus.', 'not-found');
      if (avant.exists && !d.id) return { id: ref.id };
      if (avant.get('statut') === 'retiree') throw refus('disponibilite-close', 'Cette disponibilité est retirée.');
      const version = ((avant.get('version') ?? 0) as number) + 1, statut = avant.get('statut') ?? 'brouillon';
      const libres = libresApres(saisie, engagements.docs.map((e) => e.data()));
      tx.set(ref, {
        ...saisie, uid: ctx.uid, statut, version, libres, creeLe: avant.get('creeLe') ?? ts(ctx.maintenant), majLe: ts(ctx.maintenant),
        publieeLe: avant.get('publieeLe') ?? null, expireLe: avant.get('expireLe') ?? null, motifPause: avant.get('motifPause') ?? '',
      });
      if (statut === 'publiee') annoncerDispo(tx, ref.id, version, ctx.maintenant);
      return { id: ref.id };
    });
  },
};

/** Publication, renouvellement, pause ou retrait. */
const changer: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte', statut: 'texte', expireLe: 'texte?' } },
  async faire(ctx, d) {
    const vers = choix(d, 'statut', ['publiee', 'pause', 'retiree'] as const);
    // Se retirer reste possible sans aucune affiliation.
    const profil = vers === 'publiee' ? (await enseignant(ctx)).profil : null;
    if (vers === 'publiee') await limiter(`dispo:${ctx.uid}`, 20, 1440, ctx.maintenant);
    const ref = rs('disponibilites').doc(id(d, 'id'));
    await transaction(async (tx) => {
      const x = (await tx.get(ref)).data();
      if (!x || x.uid !== ctx.uid) throw refus('introuvable', 'Cette disponibilité n\'existe plus.', 'not-found');
      if (x.statut === 'retiree') { if (vers === 'retiree') return; throw refus('disponibilite-close', 'Cette disponibilité est retirée.'); }
      const expireLe = vers === 'publiee' ? (d.expireLe ? lireEcheance(ctx, d, 'expireLe', 180) : new Date(Math.min(plusJours(ctx.maintenant, 60).getTime(), Date.parse(x.au) + 86_400_000))) : versDate(x.expireLe);
      if (vers === 'publiee' && (expireLe! <= ctx.maintenant || !segments(x as never).length)) throw refus('periode-passee', 'Cette période est terminée. Modifiez les dates.');
      if (x.statut === vers && versDate(x.expireLe)?.getTime() === expireLe?.getTime()) return;
      const version = x.version + 1;
      tx.update(ref, {
        statut: vers, version, majLe: ts(ctx.maintenant), motifPause: '', expireLe: expireLe ? ts(expireLe) : null,
        ...(vers === 'publiee' ? { publieeLe: ts(ctx.maintenant), nom: profil!.nom ?? '' } : {}),
      });
      annoncerDispo(tx, ref.id, version, ctx.maintenant);
    });
  },
};

const supprimerBrouillon: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { id: 'texte' } },
  async faire(ctx, d) {
    const ref = rs('disponibilites').doc(id(d, 'id'));
    await transaction(async (tx) => {
      const x = (await tx.get(ref)).data();
      if (!x) return;
      if (x.uid !== ctx.uid) throw refus('introuvable', 'Cette disponibilité n\'existe plus.', 'not-found');
      if (x.statut !== 'brouillon') throw refus('disponibilite-close', 'Retirez d\'abord cette disponibilité.');
      tx.delete(ref);
    });
  },
};

/** Remet à jour les fiches publiées après une mission confirmée ou rendue. */
export function recalculer(tx: Transaction, dispos: FirebaseFirestore.QueryDocumentSnapshot[], engagements: DocumentData[], maintenant: Date) {
  for (const x of dispos) {
    if (x.get('statut') === 'retiree') continue;
    const libres = libresApres(x.data(), engagements), version = x.get('version') + 1;
    if (JSON.stringify(libres) === JSON.stringify(x.get('libres'))) continue;
    tx.update(x.ref, { libres, version, majLe: ts(maintenant) });
    if (x.get('statut') === 'publiee') annoncerDispo(tx, x.id, version, maintenant);
  }
}

/** État réel d'une fiche reçue, même depuis une ancienne alerte. */
export async function etatDispo(dispoId: string, a: Date) {
  const x = (await rs('disponibilites').doc(dispoId).get()).data();
  if (!x) return 'retiree';
  return x.statut === 'publiee' && passe(x.expireLe, a) ? 'expiree' : x.statut as string;
}

// ── Appareils ────────────────────────────────────────────────────────────────

/** Un jeton n'appartient qu'à un compte : changer de compte le déplace. */
const appareil: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'identique', entree: { jeton: 'texte', plateforme: 'texte', langue: 'texte?', actif: 'booleen?' } },
  async faire(ctx, d) {
    const j = texte(d, 'jeton', { max: 4000 }), ref = rs('appareils').doc(idDe(j));
    if (booleen(d, 'actif', true)) {
      await ref.set({ jeton: j, uid: ctx.uid, plateforme: choix(d, 'plateforme', ['android', 'ios', 'web'] as const), langue: choix(d, 'langue', ['fr', 'ar', 'en'] as const, 'fr'), majLe: ts(ctx.maintenant) });
    } else if ((await ref.get()).get('uid') === ctx.uid) await ref.delete();
  },
};

const etatReseau: Action = {
  acces: 'connecte',
  contrat: { version: 1, repetition: 'lecture', entree: {} },
  async faire(ctx) {
    const c = await config();
    const profil = await rs('profils').doc(ctx.uid).get();
    return { actif: c.actif, cvMaxMo: c.cvMaxMo, cvJours: c.cvJours, analyse: c.analyse, profil: serialiser(profil.data() ?? null) };
  },
};

/** L'établissement ouvre ou ferme son espace recrutement. */
const activer: Action = {
  acces: { etablissement: 'parametres.gerer' },
  contrat: { version: 1, repetition: 'identique', entree: { actif: 'booleen' } },
  async faire(ctx: Ctx, d) {
    const actif = booleen(d, 'actif');
    if (actif && !(await config()).actif) throw refus('reseau-ferme', 'Les opportunités ne sont pas encore ouvertes.');
    await etab(ctx.institutionId).update({ recrutement: { actif, majLe: ts(ctx.maintenant), majPar: ctx.uid } });
    if (!actif) await rs('equipes').doc(ctx.institutionId).set({ fermeLe: FieldValue.serverTimestamp() }, { merge: true });
  },
};

export const actions: Record<string, Action> = {
  'reseau.etat': etatReseau, 'reseau.ouvrir': ouvrir, 'reseau.profil': enregistrerProfil, 'reseau.appareil': appareil,
  'disponibilite.apercu': apercu, 'disponibilite.enregistrer': enregistrer, 'disponibilite.statut': changer, 'disponibilite.supprimer': supprimerBrouillon,
  'parametres.recrutement': activer,
};
