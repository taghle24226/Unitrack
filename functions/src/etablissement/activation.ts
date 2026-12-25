import { DocumentData, DocumentSnapshot, Transaction } from 'firebase-admin/firestore';
import { Ctx, code, courriel, dans, empreinte, etab, jeton, journaliser, pf, plusJours, plusMois, ts, versDate } from '../noyau';

/**
 * États séparés : la facture, le paiement, le contrat et l'établissement
 * évoluent chacun de leur côté. `acces` en est la conséquence, seule valeur
 * lue par les règles Firestore et Storage.
 */
export type EtatContrat = 'enAttente' | 'essai' | 'actif' | 'grace' | 'expire' | 'resilie';
export type EtatEtablissement = 'preparation' | 'actif' | 'suspendu' | 'archive';

export function accesPour(etat: EtatEtablissement, contrat: EtatContrat): 'complet' | 'lectureSeule' | 'aucun' {
  if (etat !== 'actif') return 'aucun';
  if (contrat === 'essai' || contrat === 'actif' || contrat === 'grace') return 'complet';
  return contrat === 'expire' || contrat === 'resilie' ? 'lectureSeule' : 'aucun';
}

export const DUREE_INVITATION = 14;

/** L'empreinte seule est conservée : la base ne permet pas de rejouer un lien. */
export function inviter(tx: Transaction, ctx: Ctx, institutionId: string, nom: string, inv: {
  email: string; roles: string[]; prenom?: string; nom?: string; campus?: string[]; droits?: string[];
  inscriptionId?: string; promotion?: DocumentData;
}): string {
  const secret = jeton();
  tx.create(db_invitations(empreinte(secret)), {
    institutionId, etablissement: nom, statut: 'enAttente', creeLe: ts(ctx.maintenant), creePar: ctx.uid,
    expireLe: ts(plusJours(ctx.maintenant, DUREE_INVITATION)), ...inv,
  });
  courriel(tx, ctx, {
    a: inv.email, institutionId, sujet: `Votre accès à ${nom} sur UniTrack`,
    corps: `Vous êtes invité à rejoindre ${nom}. Ce lien est personnel et valable ${DUREE_INVITATION} jours.`,
    lien: `/invitation/${secret}`,
  });
  return secret;
}
const db_invitations = (h: string) => pf('invitations').doc(h);

/** Réglages de départ, tous modifiables par l'établissement. */
export const calendrierInitial = (fuseau: string) => ({
  fuseau, joursOuvres: [0, 1, 2, 3, 4], debutAnnee: '09-01', feries: [],
  semestres: [{ code: 'S1', debut: '09-01', fin: '01-31' }, { code: 'S2', debut: '02-01', fin: '06-30' }],
});

/**
 * Crée l'espace d'un contrat. Appelée dans la transaction qui solde la facture
 * ou autorise l'essai : le contrat porte ensuite l'identifiant de l'espace, une
 * seconde validation ne peut donc pas en créer un autre.
 */
export function creerEtablissement(tx: Transaction, ctx: Ctx, contratId: string, contrat: DocumentData): string {
  const ref = etab(contratId);
  const client = contrat.client as DocumentData;
  const publicCode = code(8);
  tx.create(ref, {
    nom: client.etablissement, sigle: client.sigle ?? '', pays: client.pays ?? '', ville: client.ville ?? '',
    langue: client.langue ?? 'fr', devise: contrat.devise, etat: 'actif', acces: 'complet', contratId,
    // Frais de scolarité : jamais activés d'office, même si l'offre les permet.
    // Ils sont propres à l'établissement et n'entrent dans aucun revenu.
    fraisActifs: false,
    modules: contrat.modules, quotas: contrat.quotas, depassementAutorise: contrat.depassementAutorise === true,
    code: publicCode, inscriptionEtudiants: 'validation', demarrage: {}, creeLe: ts(ctx.maintenant),
    responsable: { nom: client.contact, email: client.email }, demonstration: contrat.demonstration === true,
    calendrier: calendrierInitial(client.fuseau ?? 'Africa/Nouakchott'),
  });
  tx.create(pf('codes').doc(publicCode), { institutionId: ref.id });
  // Aucun barème n'est créé : tant que la scolarité n'a rien validé, les valeurs
  // d'origine de l'application s'affichent, sans règle de jury ajoutée.
  tx.create(dans(ref.id, 'compteurs').doc('effectifs'), { etudiants: 0 });
  inviter(tx, ctx, ref.id, client.etablissement, {
    email: client.email, roles: ['administrateur'], nom: client.contact, prenom: '',
  });
  journaliser(tx, ctx, 'etablissement.creation', ref.id, { contratId }, ref.id);
  return ref.id;
}

/** Ouvre, prolonge ou rétablit la période du contrat après règlement. */
export function activerContrat(tx: Transaction, ctx: Ctx, contrat: DocumentSnapshot, institution: DocumentSnapshot | null,
  facture: { id: string; objet: string }) {
  const c = contrat.data()!;
  // Une même facture n'ouvre qu'une période, même validée deux fois.
  if ((c.facturesActivees ?? []).includes(facture.id)) return;
  // Solder une facture ancienne ne rouvre pas un contrat résilié.
  if (c.statut === 'resilie') return;
  const fin = versDate(c.fin);
  // Renouvellement à temps ou pendant la grâce : la période suit la précédente.
  // Après expiration ou un essai, elle part du règlement.
  const suite = c.statut === 'actif' || c.statut === 'grace';
  const debut = suite && fin ? fin : ctx.maintenant;
  const maj: DocumentData = {
    statut: 'actif', debut: suite && c.debut ? c.debut : ts(debut), fin: ts(plusMois(debut, c.dureeMois)),
    finGrace: null, facturesActivees: [...(c.facturesActivees ?? []), facture.id], rappelPour: null,
    active: true,
  };
  let institutionId = c.institutionId as string | null;
  if (!institutionId) institutionId = creerEtablissement(tx, ctx, contrat.id, c);
  else if (institution?.exists) {
    tx.update(institution.ref, {
      acces: accesPour(institution.get('etat'), 'actif'), modules: c.modules, quotas: c.quotas,
      depassementAutorise: c.depassementAutorise === true, contratId: contrat.id,
    });
  }
  tx.update(contrat.ref, { ...maj, institutionId });
  journaliser(tx, ctx, 'contrat.activation', contrat.id, { factureId: facture.id, objet: facture.objet }, institutionId);
}
