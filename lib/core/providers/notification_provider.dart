import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../features/recrutement/application/recrutement_providers.dart'
    show avisProvider;
import '../../features/recrutement/domain/reseau.dart' show texteAvis;
import '../../models/fiche.dart';
import '../../models/rendu_model.dart';
import '../../models/user_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../l10n/langue.dart';
import '../utils/libelles.dart';
import 'accueil_providers.dart';
import 'donnees_providers.dart';
import 'settings_provider.dart';

class AppNotification {
  final String id;
  final String title;
  final String body;
  final IconData icon;
  final Color color;
  final DateTime createdAt;
  final bool isRead;

  /// Écran à ouvrir au toucher.
  final String route;

  /// Avis rangé par le serveur : il peut viser un autre établissement, et ne
  /// plus être d'actualité.
  final Fiche? avis;
  bool get caduque => avis?.oui('caduque') ?? false;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.icon,
    required this.color,
    required this.createdAt,
    required this.route,
    this.isRead = false,
    this.avis,
  });

  AppNotification avecLecture(bool lue) => AppNotification(
        id: id,
        title: title,
        body: body,
        icon: icon,
        color: color,
        createdAt: createdAt,
        route: route,
        isRead: lue,
      );
}

const _anciennete = Duration(days: 30);

final _luesProvider = StreamProvider.autoDispose<Set<String>>((ref) {
  final uid = ref.watch(currentUserProvider.select((u) => u.valueOrNull?.uid));
  return uid == null
      ? Stream.value(const {})
      : ref.watch(repositoryProvider).notificationsLues(uid);
});

/// Les notifications sont déduites des données elles-mêmes : elles sont donc
/// toujours exactes et identiques sur Android et iOS, sans serveur d'envoi.
final notificationProvider = Provider.autoDispose<List<AppNotification>>((ref) {
  final user = ref.watch(currentUserProvider).valueOrNull;
  if (user == null || !user.compteValide) return const [];
  // Titres et textes traduits : à refaire si la langue change.
  ref.watch(localeProvider);
  final brutes = switch (user.role) {
    UserRole.etudiant => _etudiant(ref, user.uid),
    UserRole.enseignant => _enseignant(ref),
    UserRole.scolarite => _scolarite(ref),
  };
  final lues = ref.watch(_luesProvider).valueOrNull ?? const <String>{};
  final limite = DateTime.now().subtract(_anciennete);
  final liste = [
    for (final n in brutes)
      if (n.createdAt.isAfter(limite)) n.avecLecture(lues.contains(n.id)),
    for (final a in ref.watch(avisProvider).valueOrNull ?? const <Fiche>[])
      _depuisAvis(a),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return liste.take(50).toList();
});

AppNotification _depuisAvis(Fiche a) {
  final (titre, detail) = texteAvis(a);
  final urgent = a.entier('detail.urgent') == 1;
  return AppNotification(
    id: a.id,
    title: titre,
    body: detail,
    icon: a.texte('type') == 'aide'
        ? Icons.support_agent_rounded
        : a.texte('type') == 'message'
            ? Icons.forum_rounded
            : Icons.handshake_outlined,
    color: urgent ? AppColors.danger : AppColors.teal,
    createdAt: a.date('creeLe') ?? DateTime.now(),
    route: '',
    isRead: a.oui('lu') || a.oui('caduque'),
    avis: a,
  );
}

final unreadCountProvider = Provider.autoDispose<int>(
    (ref) => ref.watch(notificationProvider).where((n) => !n.isRead).length);

List<AppNotification> _etudiant(Ref ref, String uid) {
  final prefs = ref.watch(prefsNotifProvider);
  final matieres = {
    for (final m in ref.watch(mesMatieresProvider).valueOrNull ?? const [])
      m.id: m.nom as String,
  };
  String nom(String id) => matieres[id] ?? t('Matière');
  return [
    if (prefs[CategorieNotif.devoirs]!) ...[
      for (final d in ref.watch(mesDevoirsProvider).valueOrNull ?? const [])
        if (d.createdAt != null)
          AppNotification(
            id: 'devoir_${d.id}',
            title: t('Nouveau devoir'),
            body: '${d.titre} (${nom(d.matiereId)})',
            icon: Icons.assignment_rounded,
            color: AppColors.primary,
            createdAt: d.createdAt!,
            route: '/etudiant/devoirs/${d.id}/rendu',
          ),
      for (final r in ref.watch(mesRendusProvider).valueOrNull ?? const [])
        if (r.corrigeAt != null)
          AppNotification(
            // Un second retour est une nouvelle, pas la même déjà lue.
            id: r.statut == StatutRendu.aReprendre
                ? 'retour_${r.id}_${r.corrigeAt!.millisecondsSinceEpoch}'
                : 'correction_${r.id}',
            title: r.statut == StatutRendu.aReprendre
                ? t('Travail à reprendre')
                : t('Devoir corrigé'),
            body: r.statut == StatutRendu.aReprendre
                ? r.devoirTitre
                : '${r.devoirTitre} : ${valeurLtr('${r.note?.toStringAsFixed(1) ?? '—'}/20')}',
            icon: Icons.rate_review_rounded,
            color: AppColors.secondary,
            createdAt: r.corrigeAt!,
            route: '/etudiant/devoirs/${r.devoirId}/rendu',
          ),
    ],
    if (prefs[CategorieNotif.notes]!) ...[
      for (final n in ref.watch(mesNotesProvider).valueOrNull ?? const [])
        if (n.updatedAt != null && !n.estVide)
          AppNotification(
            id: 'note_${n.id}_${n.updatedAt!.millisecondsSinceEpoch}',
            title: t('Notes mises à jour'),
            body: nom(n.matiereId),
            icon: Icons.grade_rounded,
            color: AppColors.amber,
            createdAt: n.updatedAt!,
            route: '/etudiant/matieres/${n.matiereId}',
          ),
      for (final r in ref.watch(mesResultatsProvider).valueOrNull ?? const [])
        if (r.publieAt != null)
          AppNotification(
            id: 'resultat_${r.id}_${r.publieAt!.millisecondsSinceEpoch}',
            title: t('Résultats publiés'),
            body: t('Votre bulletin {semestre} {anneeUniv} est disponible.',
                {'semestre': r.semestre, 'anneeUniv': r.anneeUniv}),
            icon: Icons.workspace_premium_rounded,
            color: AppColors.success,
            createdAt: r.publieAt!,
            route: AppRoutes.bulletin,
          ),
    ],
    if (prefs[CategorieNotif.messages]!)
      for (final s in ref.watch(mesSallesProvider).valueOrNull ?? const [])
        if (salleNonLue(
            s, uid, ref.watch(sallesLuesProvider).valueOrNull ?? const {}))
          AppNotification(
            id: 'salle_${s.id}_${s.dernierMessageAt!.millisecondsSinceEpoch}',
            title: s.nom,
            body: s.dernierMessage ?? t('Nouveau message'),
            icon: Icons.chat_bubble_rounded,
            color: AppColors.secondary,
            createdAt: s.dernierMessageAt!,
            route: '/chat/${s.id}',
          ),
    if (ref.watch(monEdtProvider).valueOrNull case final edt?
        when edt.publieAt != null)
      AppNotification(
        id: 'edt_${edt.id}_${edt.version}',
        title: t('Emploi du temps mis à jour'),
        body: t('Une nouvelle version (v{version}) a été publiée.',
            {'version': edt.version}),
        icon: Icons.calendar_today_rounded,
        color: AppColors.warning,
        createdAt: edt.publieAt!,
        route: AppRoutes.edt,
      ),
    for (final a in ref.watch(mesAbsencesProvider).valueOrNull ?? const [])
      AppNotification(
        id: 'absence_${a.id}_${a.justifiee}',
        title: a.justifiee ? t('Absence justifiée') : t('Absence enregistrée'),
        body: nom(a.matiereId),
        icon:
            a.justifiee ? Icons.check_circle_rounded : Icons.event_busy_rounded,
        color: a.justifiee ? AppColors.success : AppColors.danger,
        createdAt: a.date,
        route: AppRoutes.absences,
      ),
  ];
}

List<AppNotification> _enseignant(Ref ref) => [
      for (final r
          in ref.watch(rendusEnseignantProvider).valueOrNull ?? const [])
        if (r.statut == StatutRendu.rendu && r.rendusAt != null)
          AppNotification(
            id: 'rendu_${r.id}_${r.rendusAt!.millisecondsSinceEpoch}',
            title: t('Travail à corriger'),
            body: '${r.etudiantNom} — ${r.devoirTitre}',
            icon: Icons.rate_review_rounded,
            color: AppColors.secondary,
            createdAt: r.rendusAt!,
            route: '/enseignant/rendus/${r.id}',
          ),
    ];

List<AppNotification> _scolarite(Ref ref) => [
      if (ref
              .watch(currentUserProvider)
              .valueOrNull
              ?.peutUn(const ['membres.gerer', 'membres.valider']) ??
          false)
        for (final u
            in ref.watch(comptesEnAttenteProvider).valueOrNull ?? const [])
          AppNotification(
            id: 'compte_${u.uid}',
            title: t('Compte à valider'),
            body: '${u.nomComplet} (${libellesRoles(u.roles)})',
            icon: Icons.verified_user_rounded,
            color: AppColors.warning,
            createdAt: u.createdAt,
            route: AppRoutes.utilisateurs,
          ),
    ];
