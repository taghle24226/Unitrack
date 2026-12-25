import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/listes/liste_serveur.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/router.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/utils/montants.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';
import '../../../services/conflits_edt.dart';
import '../../auth/providers/session_provider.dart';
import '../../recrutement/presentation/fils.dart';
import '../dossiers/demandes_screens.dart' show libelleObjet;
import '../dossiers/dossiers.dart';
import '../etablissement/assistance_screen.dart';
import '../etablissement/reglages_screens.dart';

class DashboardScolariteScreen extends ConsumerWidget {
  const DashboardScolariteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final acces =
        user?.peutUn(const ['membres.gerer', 'membres.valider']) ?? false;
    final publie = user?.peut('resultats.publier') ?? false;
    final plannings = user?.peut('structure.gerer') ?? false;
    final comptes = acces
        ? ref.watch(comptesEnAttenteProvider)
        : const AsyncData(<UserModel>[]);
    final conflits = plannings
        ? ref.watch(conflitsProvider)
        : const AsyncData(<ConflitEdt>[]);
    final resultats = publie
        ? ref.watch(resultatsAVerifierProvider)
        : const AsyncData(<ResultatsAVerifier>[]);
    final admissions = user?.peut('admissions.gerer') ?? false;
    final plaintes = user?.peut('reclamations.traiter') ?? false;
    final reglages = user?.peut('parametres.gerer') ?? false;
    // Seuls les premiers dossiers sont lus ; le serveur compte les autres.
    (AsyncValue<List<Fiche>>, int?) aTraiter(
        bool droit, String collection, String statut) {
      if (!droit) return (const AsyncData([]), null);
      final r = RequeteListe(collection, filtres: {'statut': statut});
      return (
        ref.watch(premiersDossiers(r)),
        ref.watch(totalListeProvider(r)).valueOrNull
      );
    }

    final (candidatures, nCandidatures) =
        aTraiter(admissions, 'candidatures', 'deposee');
    final (reclamations, nReclamations) =
        aTraiter(plaintes, 'reclamations', 'ouverte');
    final recrute = (user?.peut('recrutement.repondre') ?? false) &&
        (ref.watch(etablissementProvider).valueOrNull?.recrutement ?? false);
    final etapes = reglages ? ref.watch(demarrageProvider) : const [];
    final faites = etapes.where((e) => e.fait).length;
    return TableauDeBord(
      sousTitre: (u) => libellesRoles(u.roles),
      principal: [
        for (final a in ref.watch(annoncesPlateformeProvider).take(2))
          LigneDonnee(
            icone: Icons.campaign_rounded,
            titre: a.texte('titre'),
            detail: a.texte('texte'),
            onTap: () => context.ouvrir(AppRoutes.assistance),
          ),
        if (faites < etapes.length)
          LigneDonnee(
            icone: Icons.rocket_launch_rounded,
            titre: t('Mise en route de l\'établissement'),
            detail: t('{n} étapes faites sur {total}',
                {'n': faites, 'total': etapes.length}),
            onTap: () => context.ouvrir(AppRoutes.demarrage),
          ),
        if (acces)
          SectionAccueil<UserModel>(
            titre: t('Comptes en attente'),
            compteur: acces
                ? ref.watch(totalListeProvider(membresEnAttente)).valueOrNull
                : null,
            onLien: () =>
                context.ouvrir('${AppRoutes.utilisateurs}?filtre=attente'),
            valeur: comptes,
            vide: t('Aucun compte à valider.'),
            ligne: (u) => LigneAccueil(
              icone: Icons.verified_user_rounded,
              couleur: AppColors.amber,
              titre: u.nomComplet.isEmpty ? u.email : u.nomComplet,
              detail: [
                libellesRoles(u.roles),
                ilYA(u.createdAt),
              ].join(' · '),
              onTap: () =>
                  context.ouvrir('${AppRoutes.utilisateurs}?filtre=attente'),
            ),
          ),
        if (admissions)
          SectionAccueil<Fiche>(
            titre: t('Candidatures à étudier'),
            compteur: nCandidatures,
            onLien: () => context.ouvrir(AppRoutes.candidatures),
            valeur: candidatures,
            vide: t('Aucune candidature à étudier.'),
            ligne: (c) => LigneAccueil(
              icone: Icons.how_to_reg_rounded,
              couleur: AppColors.indigo,
              titre: '${c.texte('prenom')} ${c.texte('nom')}',
              detail:
                  '${c.texte('filiere')} ${c.texte('niveau')} · ${jourDe(c.date('deposeeLe'))}',
              onTap: () => context.ouvrir(AppRoutes.candidatures),
            ),
          ),
        if (recrute) const SectionRecrutement(),
        if (plannings)
          SectionAccueil<ConflitEdt>(
            titre: t('Conflits de planning'),
            compteur: conflits.valueOrNull?.length,
            onLien: () => context.ouvrir(AppRoutes.publierEdt),
            valeur: conflits,
            iconeVide: Icons.event_available_rounded,
            vide: t('Aucun conflit de salle, d\'enseignant ou de promotion.'),
            ligne: (c) => LigneAccueil(
              icone: Icons.warning_amber_rounded,
              couleur: AppColors.danger,
              titre: titreConflit(c),
              detail: detailConflit(c),
              onTap: () => context.ouvrir(
                  '${AppRoutes.publierEdt}?promo=${c.a.promoId}&jour=${c.a.jour}'),
            ),
          ),
      ],
      suivi: [
        if (user?.peut('rapports.lire') ?? false) const _Indicateurs(),
        if (plaintes)
          SectionAccueil<Fiche>(
            titre: t('Réclamations à traiter'),
            compteur: nReclamations,
            onLien: () => context.ouvrir(AppRoutes.reclamations),
            valeur: reclamations,
            vide: t('Aucune réclamation en attente.'),
            ligne: (r) => LigneAccueil(
              icone: Icons.feedback_rounded,
              couleur: AppColors.amber,
              titre: r.texte('etudiantNom'),
              detail:
                  '${libelleObjet(r.texte('objet'))} · ${jourDe(r.date('deposeeLe'))}',
              onTap: () => context.ouvrir(AppRoutes.reclamations),
            ),
          ),
        if (publie)
          SectionAccueil<ResultatsAVerifier>(
            titre: t('Résultats à vérifier'),
            compteur: resultats.valueOrNull?.length,
            onLien: () => context.ouvrir(AppRoutes.publierResultats),
            valeur: resultats,
            vide: t('Tous les résultats du semestre sont publiés.'),
            ligne: (r) {
              final interrompue = r.publication?.interrompue ?? false;
              return LigneAccueil(
                icone: interrompue
                    ? Icons.pending_rounded
                    : Icons.fact_check_rounded,
                couleur: interrompue ? AppColors.danger : AppColors.secondary,
                titre: '${r.promo.label} · ${t(Semestre.label(r.semestre))}',
                detail: interrompue
                    ? t('Publication inachevée, à reprendre')
                    : t('Aperçu à vérifier avant publication'),
                onTap: () => context.ouvrir('${AppRoutes.publierResultats}'
                    '?promo=${r.promo.id}&semestre=${r.semestre}'),
              );
            },
          ),
      ],
    );
  }
}

/// Repères de l'établissement. Chacun mène à la liste qui l'explique, et les
/// montants n'apparaissent qu'à qui a le droit de les lire.
class _Indicateurs extends ConsumerWidget {
  const _Indicateurs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final etab = ref.watch(etablissementProvider).valueOrNull;
    final effectif =
        ref.watch(dossierEtabProvider('compteurs/effectifs')).valueOrNull;
    final finances =
        (etab?.fraisActifs ?? false) && (user?.peut('finances.lire') ?? false);
    final reste = finances
        ? ref
            .watch(sommeListeProvider(
                (requete: RequeteListe('frais'), champ: 'solde')))
            .valueOrNull
        : null;
    void ouvrir(String route) {
      if (user != null && peutOuvrir(user, route)) context.ouvrir(route);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitreSection(t('Repères')),
        const SizedBox(height: 8),
        LigneDonnee(
          icone: Icons.school_rounded,
          titre: t('Étudiants inscrits'),
          detail: t('Inscriptions actives, une par étudiant'),
          valeur: '${effectif?.entier('etudiants') ?? '—'}',
          onTap: () => ouvrir(AppRoutes.etudiantsScolarite),
        ),
        if (reste != null) ...[
          const SizedBox(height: 8),
          LigneDonnee(
            icone: Icons.payments_rounded,
            titre: t('Reste à encaisser'),
            detail: t('Frais de scolarité de l\'établissement'),
            valeur: montantTexte(reste, etab?.devise ?? 'MRU'),
            onTap: () => ouvrir(AppRoutes.frais),
          ),
        ],
        const SizedBox(height: 8),
        LigneDonnee(
          icone: Icons.analytics_rounded,
          titre: t('Résultats et assiduité'),
          detail: t('Par campus, année et formation'),
          onTap: () => ouvrir(AppRoutes.statistiques),
        ),
      ],
    );
  }
}
