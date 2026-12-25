import 'package:flutter/material.dart';

import '../../../models/user_model.dart';
import '../../constants/app_routes.dart';
import '../../l10n/langue.dart';
import '../../router.dart';

class Destination {
  final IconData icone;
  final String label;
  final String route;

  /// Présente dans la barre du téléphone. Les autres y sont accessibles depuis
  /// les raccourcis de l'accueil et le profil.
  final bool principale;

  /// Libellé de la barre du téléphone, où la place manque.
  final String? court;

  /// Intertitre du panneau latéral, au-dessus de cette entrée.
  final String? groupe;

  const Destination(this.icone, this.label, this.route,
      {this.principale = false, this.court, this.groupe});
}

/// Destinations de l'espace ouvert. L'[assistant] disparaît s'il est désactivé
/// dans les paramètres, et [frais] si l'établissement ne les suit pas ici.
///
/// Dans l'administration, chacun ne voit que ce que ses droits ouvrent.
List<Destination> destinationsDe(UserModel user,
        {bool assistant = true, bool frais = false}) =>
    switch (user.role) {
      UserRole.etudiant => [
          Destination(
              Icons.home_rounded, t('Accueil'), AppRoutes.dashboardEtudiant,
              principale: true),
          Destination(
              Icons.today_rounded, t('Aujourd\'hui'), AppRoutes.aujourdhui),
          Destination(
              Icons.groups_rounded, t('Mes classes'), AppRoutes.classesEtudiant,
              principale: true, court: t('Classes')),
          Destination(
              Icons.menu_book_rounded, t('Mes matières'), AppRoutes.matieres),
          Destination(
              Icons.assignment_rounded, t('Mes devoirs'), AppRoutes.devoirs,
              principale: true, court: t('Devoirs')),
          Destination(Icons.grade_rounded, t('Mes notes'), AppRoutes.notes,
              principale: true, court: t('Notes')),
          Destination(Icons.calendar_month_rounded, t('Emploi du temps'),
              AppRoutes.edt),
          Destination(
              Icons.forum_rounded, t('Discussions'), AppRoutes.chatList),
          Destination(
              Icons.event_busy_rounded, t('Mes absences'), AppRoutes.absences),
          Destination(Icons.workspace_premium_rounded, t('Bulletin'),
              AppRoutes.bulletin),
          Destination(Icons.folder_shared_rounded, t('Mes démarches'),
              AppRoutes.demarches),
          Destination(Icons.flag_rounded, t('Objectifs et simulation'),
              AppRoutes.prediction),
          Destination(
              Icons.search_rounded, t('Recherche'), AppRoutes.recherche),
          if (assistant)
            Destination(Icons.auto_stories_rounded, t('Assistant de révision'),
                AppRoutes.assistant),
          Destination(Icons.person_rounded, t('Profil'), AppRoutes.profil,
              principale: true),
        ],
      UserRole.enseignant => [
          Destination(
              Icons.home_rounded, t('Accueil'), AppRoutes.dashboardEnseignant,
              principale: true),
          Destination(Icons.calendar_month_rounded, t('Mon planning'),
              AppRoutes.edtEnseignant,
              principale: true, court: t('Planning')),
          Destination(Icons.groups_rounded, t('Mes classes'),
              AppRoutes.classesEnseignant,
              principale: true, court: t('Classes')),
          Destination(Icons.menu_book_rounded, t('Mes cours'),
              AppRoutes.coursEnseignant),
          Destination(Icons.rate_review_rounded, t('Rendus'), AppRoutes.rendus,
              principale: true),
          Destination(Icons.edit_note_rounded, t('Saisir les notes'),
              AppRoutes.notesEnseignant),
          Destination(Icons.how_to_reg_rounded, t('Absences'),
              AppRoutes.absencesEnseignant),
          Destination(Icons.handshake_outlined, t('Opportunités'),
              AppRoutes.opportunites),
          Destination(
              Icons.timer_rounded, t('Mes heures'), AppRoutes.mesHeures),
          Destination(Icons.search_rounded, t('Recherche'),
              AppRoutes.rechercheEnseignant),
          Destination(
              Icons.person_rounded, t('Profil'), AppRoutes.profilEnseignant,
              principale: true),
        ],
      UserRole.scolarite => _administration(user, frais),
    };

/// La barre du téléphone montre l'accueil, le profil et les trois premières
/// pages ouvertes à la personne ; les autres sont dans les raccourcis.
List<Destination> _administration(UserModel user, bool frais) {
  final pages = [
    Destination(
        Icons.school_rounded, t('Étudiants'), AppRoutes.etudiantsScolarite,
        groupe: t('Scolarité')),
    Destination(
        Icons.how_to_reg_rounded, t('Candidatures'), AppRoutes.candidatures),
    Destination(Icons.workspace_premium_rounded, t('Résultats'),
        AppRoutes.publierResultats),
    Destination(Icons.description_rounded, t('Documents'), AppRoutes.documents),
    Destination(
        Icons.feedback_rounded, t('Réclamations'), AppRoutes.reclamations),
    Destination(
        Icons.calendar_view_week_rounded, t('Plannings'), AppRoutes.publierEdt,
        groupe: t('Pédagogie')),
    Destination(Icons.edit_calendar_rounded, t('Examens'), AppRoutes.examens),
    Destination(
        Icons.co_present_rounded, t('Charge des enseignants'), AppRoutes.charge,
        court: t('Charge')),
    Destination(
        Icons.handshake_outlined, t('Recrutement'), AppRoutes.recrutement),
    Destination(
        Icons.stars_rounded, t('Modules et crédits'), AppRoutes.credits),
    Destination(Icons.groups_rounded, t('Classes'), AppRoutes.classesScolarite),
    Destination(
        Icons.tune_rounded, t('Barème et poids'), AppRoutes.configCalcul),
    if (frais)
      Destination(
          Icons.payments_rounded, t('Frais de scolarité'), AppRoutes.frais,
          groupe: t('Finances')),
    Destination(
        Icons.analytics_rounded, t('Statistiques'), AppRoutes.statistiques,
        groupe: t('Établissement')),
    Destination(
        Icons.people_alt_rounded, t('Équipe et accès'), AppRoutes.utilisateurs,
        court: t('Équipe')),
    Destination(Icons.account_tree_rounded, t('Campus et formations'),
        AppRoutes.structure),
    Destination(Icons.domain_rounded, t('Réglages'), AppRoutes.parametres),
    Destination(
        Icons.receipt_long_rounded, t('Abonnement'), AppRoutes.abonnement),
    Destination(
        Icons.support_agent_rounded, t('Assistance'), AppRoutes.assistance),
    Destination(Icons.download_rounded, t('Exporter'), AppRoutes.export),
  ];
  final ouvertes = <Destination>[];
  String? groupe, affiche;
  for (final d in pages) {
    groupe = d.groupe ?? groupe;
    if (!peutOuvrir(user, d.route)) continue;
    ouvertes.add(Destination(d.icone, d.label, d.route,
        court: d.court,
        principale: ouvertes.length < 3,
        groupe: groupe == affiche ? null : groupe));
    affiche = groupe;
  }
  return [
    Destination(Icons.home_rounded, t('Accueil'), AppRoutes.dashboardScolarite,
        principale: true),
    ...ouvertes,
    Destination(Icons.person_rounded, t('Profil'), AppRoutes.profilScolarite,
        principale: true),
  ];
}

/// Console du propriétaire : six groupes, distincts des établissements.
List<Destination> destinationsConsole(UserModel user) => [
      for (final d in _console())
        if (peutConsole(user, d.route)) d,
    ];

List<Destination> _console() => [
      Destination(
          Icons.space_dashboard_rounded, t('Vue générale'), AppRoutes.console,
          principale: true, court: t('Vue')),
      Destination(Icons.apartment_rounded, t('Établissements'),
          AppRoutes.consoleEtablissements,
          principale: true, court: t('Clients')),
      Destination(Icons.handshake_rounded, t('Offres et contrats'),
          AppRoutes.consoleOffres,
          principale: true, court: t('Offres')),
      Destination(Icons.receipt_long_rounded, t('Facturation'),
          AppRoutes.consoleFacturation,
          principale: true, court: t('Factures')),
      Destination(Icons.support_agent_rounded, t('Assistance'),
          AppRoutes.consoleAssistance,
          principale: true),
      Destination(Icons.handshake_outlined, t('Réseau de vacations'),
          AppRoutes.consoleReseau),
      Destination(Icons.policy_rounded, t('Paramètres et audit'),
          AppRoutes.consoleParametres),
    ];

/// Destination affichée : la plus précise dont l'adresse contient [chemin].
String? destinationActive(List<Destination> liste, String chemin) {
  final candidates = [
    for (final d in liste)
      if (chemin == d.route || chemin.startsWith('${d.route}/')) d.route,
  ]..sort((a, b) => b.length.compareTo(a.length));
  return candidates.firstOrNull;
}

/// Pages de tous les espaces, atteintes par l'en-tête et le profil sur
/// téléphone.
List<Destination> destinationsCommunes({required bool console}) => [
      if (console)
        Destination(Icons.swap_horiz_rounded, t('Mes établissements'),
            AppRoutes.etablissements)
      else
        Destination(Icons.notifications_rounded, t('Notifications'),
            AppRoutes.notifications),
      Destination(Icons.settings_rounded, t('Paramètres'), AppRoutes.settings),
    ];
