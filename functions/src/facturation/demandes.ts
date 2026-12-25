import { randomInt } from 'node:crypto';
import { DocumentData, FieldValue } from 'firebase-admin/firestore';
import {
  Action, Donnees, EMULATEUR, choix, courriel, db, email, empreinte, entier, fuseau, id, jeton, limiter, pf,
  refus, serialiser, texte, transaction, ts,
} from '../noyau';

// ── Demande d'une université ─────────────────────────────────────────────────

const demander: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const adresse = email(d);
    await limiter(`demande:${adresse}`, 5, 24 * 60, ctx.maintenant);
    await limiter(`demande-origine:${ctx.origine}`, 30, 60, ctx.maintenant);
    const offreId = id(d, 'offreId');
    if (!(await pf('offres').doc(offreId).get()).get('publiee')) throw refus('offre', 'Cette offre n\'est plus proposée.');
    const ref = pf('demandes').doc();
    const secret = String(randomInt(100000, 1000000));
    const suivi = jeton();
    const lot = db.batch();
    lot.create(ref, {
      type: choix(d, 'type', ['devis', 'demonstration', 'essai'] as const, 'devis'), offreId, statut: 'aConfirmer',
      client: {
        etablissement: texte(d, 'etablissement', { max: 150 }), sigle: texte(d, 'sigle', { max: 20, facultatif: true }),
        contact: texte(d, 'contact', { max: 100 }), email: adresse, telephone: texte(d, 'telephone', { max: 30, facultatif: true }),
        pays: texte(d, 'pays', { max: 60 }), ville: texte(d, 'ville', { max: 80, facultatif: true }),
        langue: choix(d, 'langue', ['fr', 'ar', 'en'] as const, 'fr'),
        fuseau: fuseau(d), statutJuridique: choix(d, 'statutJuridique', ['public', 'prive'] as const, 'public'),
      },
      etudiants: entier(d, 'etudiants', 1, 1_000_000), campus: entier(d, 'campus', 1, 1000, 1),
      message: texte(d, 'message', { max: 2000, facultatif: true }), demonstration: EMULATEUR,
      creeLe: ts(ctx.maintenant),
    });
    // Secrets à part : l'équipe lit la demande, jamais le code du contact.
    lot.create(ref.collection('prive').doc('acces'), { code: empreinte(ref.id + secret), essais: 0, suivi: empreinte(suivi) });
    courriel(lot, ctx, { a: adresse, sujet: 'Confirmez votre demande UniTrack', corps: `Votre code de confirmation : ${secret}. Ce lien personnel ouvre le suivi de votre dossier.`, code: secret,
      lien: `/offres/suivi?dossier=${ref.id}&cle=${suivi}` });
    await lot.commit();
    return { demandeId: ref.id, suivi };
  },
};

const confirmerContact: Action = {
  acces: 'public',
  async faire(ctx, d) {
    const ref = pf('demandes').doc(id(d, 'demandeId'));
    const saisi = empreinte(ref.id + texte(d, 'code', { max: 10 }));
    const ok = await transaction(async (tx) => {
      const [dem, acces] = await tx.getAll(ref, ref.collection('prive').doc('acces'));
      if (!acces.exists) throw refus('introuvable', 'Demande introuvable.', 'not-found');
      if (dem.get('statut') !== 'aConfirmer') return true;
      if (acces.get('essais') >= 5) throw refus('trop-essais', 'Trop de tentatives. Refaites une demande.', 'resource-exhausted');
      if (acces.get('code') !== saisi) {
        tx.update(acces.ref, { essais: FieldValue.increment(1) });
        return false;
      }
      tx.update(ref, { statut: 'confirmee', confirmeeLe: ts(ctx.maintenant) });
      return true;
    });
    // Hors transaction : un refus à l'intérieur annulerait le décompte.
    if (!ok) throw refus('code', 'Code incorrect.');
  },
};

/** Le lien de suivi donne accès à ce seul dossier commercial. */
export async function dossierSuivi(d: Donnees) {
  const ref = pf('demandes').doc(id(d, 'demandeId'));
  const [dem, acces] = await db.getAll(ref, ref.collection('prive').doc('acces'));
  if (!acces.exists || acces.get('suivi') !== empreinte(texte(d, 'suivi'))) {
    throw refus('introuvable', 'Demande introuvable.', 'not-found');
  }
  return dem;
}

const vue = (s: FirebaseFirestore.QuerySnapshot) => s.docs.map((x) => ({ id: x.id, ...(serialiser(x.data()) as object) }));

const suivre: Action = {
  acces: 'public',
  async faire(_, d) {
    const dem = await dossierSuivi(d);
    const [devis, contrats, factures, paiements, societe] = await Promise.all([
      pf('devis').where('demandeId', '==', dem.id).get(), pf('contrats').where('demandeId', '==', dem.id).get(), pf('factures').where('demandeId', '==', dem.id).get(),
      pf('paiements').where('demandeId', '==', dem.id).get(), pf('parametres').doc('societe').get(),
    ]);
    return {
      demande: { id: dem.id, ...(serialiser(dem.data()) as object) },
      devis: vue(devis).filter((x) => (x as DocumentData).statut !== 'brouillon'),
      contrats: contrats.docs.map((c) => ({
        id: c.id, statut: c.get('statut'), demarrage: c.get('demarrage') ?? '', ouvert: !!c.get('institutionId'),
        fin: serialiser(c.get('fin') ?? null), bonCommande: serialiser(c.get('bonCommande') ?? null),
      })),
      factures: vue(factures), paiements: vue(paiements), societe: serialiser(societe.data() ?? {}),
    };
  },
};

export const actions: Record<string, Action> = {
  'public.demande': demander,
  'public.confirmer': confirmerContact,
  'public.suivi': suivre,
};
