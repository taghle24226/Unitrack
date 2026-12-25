import { DocumentData } from 'firebase-admin/firestore';
import { accesPour } from '../etablissement/activation';
import { Ctx, courriel, etab, journaliser, pf, plusJours, transaction, ts, versDate } from '../noyau';
import { renouvelerContrat } from './contrats';

// ── Échéances ────────────────────────────────────────────────────────────────

/** Une fois par jour. Rejouable : chaque transition vérifie l'état courant. */
export async function echeances(ctx: Ctx) {
  const suivi = { rappels: 0, graces: 0, expirations: 0, devis: 0 };
  const contrats = await pf('contrats').where('statut', 'in', ['essai', 'actif', 'grace']).get();
  for (const { ref } of contrats.docs) {
    let aRenouveler = false;
    await transaction(async (tx) => {
      const c = await tx.get(ref);
      const fin = versDate(c.get('fin'));
      if (!fin) return;
      const inst = await tx.get(etab(c.get('institutionId')));
      const statut = c.get('statut');
      const passer = (vers: 'grace' | 'expire', plus: DocumentData = {}) => {
        tx.update(ref, { statut: vers, ...plus });
        tx.update(inst.ref, { acces: accesPour(inst.get('etat'), vers) });
        courriel(tx, ctx, {
          a: c.get('client.email'), institutionId: inst.id,
          sujet: vers === 'grace' ? 'Votre abonnement est arrivé à échéance' : 'Votre espace est en lecture seule',
          corps: vers === 'grace' ? 'Votre accès reste complet, selon les conditions de votre contrat. Seuls les responsables reçoivent ce message.' : 'Vos données sont conservées. Consultation et export restent possibles.',
        });
        journaliser(tx, ctx, `contrat.${vers}`, ref.id, {}, inst.id);
      };
      if (statut !== 'grace' && fin <= ctx.maintenant) {
        const finGrace = plusJours(fin, statut === 'essai' ? 0 : c.get('graceJours') ?? 0);
        // Continuité prévue au contrat : l'accès n'est jamais réduit seul.
        const continu = statut !== 'essai' && c.get('retard') !== 'lectureSeule';
        if (continu || finGrace > ctx.maintenant) {
          passer('grace', { finGrace: ts(finGrace) });
          suivi.graces++;
        } else {
          passer('expire', { finGrace: null });
          suivi.expirations++;
        }
      } else if (statut === 'grace' && c.get('retard') === 'lectureSeule' && versDate(c.get('finGrace'))! <= ctx.maintenant) {
        passer('expire', { finGrace: null });
        suivi.expirations++;
      } else if (statut !== 'grace' && plusJours(fin, -30) <= ctx.maintenant && !c.get('rappelPour')?.isEqual?.(c.get('fin'))) {
        tx.update(ref, { rappelPour: c.get('fin') });
        courriel(tx, ctx, { a: c.get('client.email'), institutionId: inst.id, sujet: 'Votre abonnement arrive à échéance', corps: `Échéance le ${fin.toISOString().slice(0, 10)}.` });
        suivi.rappels++;
        aRenouveler = statut === 'actif' && c.get('renouvellementAuto') === true;
      }
    });
    if (aRenouveler) await renouvelerContrat(ctx, ref.id);
  }
  const devis = await pf('devis').where('statut', '==', 'envoye').get();
  for (const x of devis.docs) {
    if (versDate(x.get('valableJusquau'))! < ctx.maintenant) {
      await x.ref.update({ statut: 'expire' });
      suivi.devis++;
    }
  }
  return suivi;
}
