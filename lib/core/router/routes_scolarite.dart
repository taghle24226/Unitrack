import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../features/charge/presentation/charge_screen.dart';
import '../../features/classes/classe_screen.dart';
import '../../features/classes/classes_screen.dart';
import '../../features/examens/examens_screen.dart';
import '../../features/scolarite/config_calcul/config_calcul_screen.dart';
import '../../features/scolarite/credits/credits_screen.dart';
import '../../features/scolarite/dashboard/dashboard_scolarite_screen.dart';
import '../../features/scolarite/dossiers/demandes_screens.dart';
import '../../features/scolarite/dossiers/etudiants_screen.dart';
import '../../features/scolarite/dossiers/frais_screen.dart';
import '../../features/scolarite/edt_publish/publier_edt_screen.dart';
import '../../features/scolarite/etablissement/assistance_screen.dart';
import '../../features/scolarite/etablissement/reglages_screens.dart';
import '../../features/scolarite/etablissement/structure_screen.dart';
import '../../features/scolarite/profil/profil_scolarite_screen.dart';
import '../../features/scolarite/resultats/publier_resultats_screen.dart';
import '../../features/scolarite/statistiques/statistiques_screen.dart';
import '../../features/scolarite/utilisateurs/utilisateurs_screen.dart';
import '../../models/promo.dart';
import '../constants/app_routes.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../widgets/ui.dart';
import 'routes_reseau.dart';

/// Pages réglées par promotion : elles attendent le catalogue de
/// l'établissement, et expliquent quoi faire s'il est vide.
class AvecPromos extends ConsumerWidget {
  final Widget Function(List<Promo> promos) page;
  const AvecPromos(this.page, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promos = ref.watch(promosProvider);
    final liste = promos.valueOrNull;
    if (liste != null && liste.isNotEmpty) return page(liste);
    final gere =
        ref.watch(currentUserProvider).valueOrNull?.peut('structure.gerer') ??
            false;
    return Scaffold(
      appBar: barreApp(t('Formations'), accueil: AppRoutes.dashboardScolarite),
      body: VueAsync(
        valeur: promos,
        reessayer: () => ref.invalidate(filieresProvider),
        contenu: (_) => EtatVide(
          icone: Icons.account_tree_rounded,
          titre: t('Aucune formation ouverte'),
          message: t('Ajoutez une filière et ses niveaux pour continuer.'),
          action: gere
              ? FilledButton(
                  onPressed: () => context.ouvrir(AppRoutes.structure),
                  child: Text(t('Ajouter une formation')))
              : null,
        ),
      ),
    );
  }
}

final routesScolarite = <RouteBase>[
  ...routesRecrutement,
  GoRoute(
      path: AppRoutes.dashboardScolarite,
      builder: (_, __) => const DashboardScolariteScreen()),
  GoRoute(
      path: AppRoutes.configCalcul,
      builder: (_, __) => const ConfigCalculScreen()),
  GoRoute(
      path: AppRoutes.credits,
      builder: (_, __) => AvecPromos((p) => CreditsScreen(promos: p))),
  GoRoute(
      path: AppRoutes.publierResultats,
      builder: (_, state) => AvecPromos((p) => PublierResultatsScreen(
            promos: p,
            promo: Promo.depuisId(state.uri.queryParameters['promo'] ?? ''),
            semestre: state.uri.queryParameters['semestre'],
          ))),
  GoRoute(
      path: AppRoutes.publierEdt,
      builder: (_, state) => AvecPromos((p) => PublierEdtScreen(
            promos: p,
            promo: Promo.depuisId(state.uri.queryParameters['promo'] ?? ''),
            jour: int.tryParse(state.uri.queryParameters['jour'] ?? ''),
          ))),
  GoRoute(path: AppRoutes.examens, builder: (_, __) => const ExamensScreen()),
  GoRoute(path: AppRoutes.charge, builder: (_, __) => const ChargeScreen()),
  GoRoute(
      path: AppRoutes.utilisateurs,
      builder: (_, state) => UtilisateursScreen(
          enAttente: state.uri.queryParameters['filtre'] == 'attente')),
  GoRoute(
      path: AppRoutes.statistiques,
      builder: (_, __) => AvecPromos((p) => StatistiquesScreen(promos: p))),
  GoRoute(
      path: AppRoutes.profilScolarite,
      builder: (_, __) => const ProfilScolariteScreen()),
  GoRoute(
      path: AppRoutes.etudiantsScolarite,
      builder: (_, __) => const EtudiantsScreen()),
  GoRoute(
      path: '${AppRoutes.etudiantsScolarite}/import',
      builder: (_, __) => const ImportEtudiantsScreen()),
  GoRoute(
      path: '${AppRoutes.etudiantsScolarite}/:matricule',
      builder: (_, state) =>
          EtudiantScreen(matricule: state.pathParameters['matricule']!)),
  GoRoute(
      path: AppRoutes.candidatures,
      builder: (_, __) => const CandidaturesScreen()),
  GoRoute(
      path: AppRoutes.documents, builder: (_, __) => const DocumentsScreen()),
  GoRoute(
      path: AppRoutes.reclamations,
      builder: (_, __) => const ReclamationsScreen()),
  GoRoute(path: AppRoutes.frais, builder: (_, __) => const FraisScreen()),
  GoRoute(
      path: AppRoutes.structure,
      builder: (_, state) =>
          StructureScreen(vue: state.uri.queryParameters['vue'])),
  GoRoute(
      path: AppRoutes.parametres, builder: (_, __) => const ParametresScreen()),
  GoRoute(
      path: AppRoutes.demarrage, builder: (_, __) => const DemarrageScreen()),
  GoRoute(
      path: AppRoutes.abonnement, builder: (_, __) => const AbonnementScreen()),
  GoRoute(
      path: AppRoutes.assistance, builder: (_, __) => const AssistanceScreen()),
  GoRoute(
      path: '${AppRoutes.assistance}/:id',
      builder: (_, state) => TicketScreen(id: state.pathParameters['id']!)),
  GoRoute(path: AppRoutes.export, builder: (_, __) => const ExportScreen()),
  GoRoute(
      path: AppRoutes.classesScolarite,
      builder: (_, __) => const ClassesScreen()),
  GoRoute(
      path: '${AppRoutes.classesScolarite}/:id',
      builder: (_, state) => ClasseScreen(id: state.pathParameters['id']!)),
];
