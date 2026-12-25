import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/affichage_provider.dart';
import '../../core/providers/rappels_provider.dart';
import '../../core/providers/recherche_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/widgets/ui.dart';
import '../../models/user_model.dart';
import '../auth/providers/session_provider.dart';
import 'experimental_section.dart';
import 'aide.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sombre = ref.watch(themeProvider) == ThemeMode.dark;
    final langue = ref.watch(localeProvider).languageCode;
    final affichage = ref.watch(prefsAffichageProvider);
    final role = ref.watch(currentUserProvider).valueOrNull?.role;
    final etudiant = role == UserRole.etudiant;
    final prefs = ref.watch(prefsNotifProvider);

    Widget categorie(CategorieNotif c, IconData icone, String titre) =>
        _Interrupteur(
          icone: icone,
          titre: titre,
          valeur: prefs[c]!,
          onChange: (v) => ref.read(prefsNotifProvider.notifier).definir(c, v),
        );

    return PageListe(
      titre: t('Paramètres'),
      accueil: AppRoutes.splash,
      body: ListView(
        padding: margesPage(context, sousBarre: true),
        children: [
          _Groupe(t('Apparence'), [
            _Interrupteur(
              icone:
                  sombre ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
              titre: t('Mode sombre'),
              valeur: sombre,
              onChange: (_) => ref.read(themeProvider.notifier).toggle(),
            ),
            _Interrupteur(
              icone: Icons.blur_off_rounded,
              titre: t('Réduire la transparence'),
              detail: t('Remplace l\'effet de verre par des fonds opaques.'),
              valeur: affichage.sansTransparence,
              onChange: (v) => ref
                  .read(prefsAffichageProvider.notifier)
                  .definir(sansTransparence: v),
            ),
            _Interrupteur(
              icone: Icons.motion_photos_off_rounded,
              titre: t('Réduire les animations'),
              valeur: affichage.sansAnimations,
              onChange: (v) => ref
                  .read(prefsAffichageProvider.notifier)
                  .definir(sansAnimations: v),
            ),
          ]),
          _Groupe(t('Langue'), [
            for (final locale in supportedLocales)
              ListTile(
                title: Text(
                    languageNames[locale.languageCode] ?? locale.languageCode),
                selected: locale.languageCode == langue,
                trailing: locale.languageCode == langue
                    ? Icon(Icons.check_rounded, color: context.accent)
                    : null,
                onTap: () => ref
                    .read(localeProvider.notifier)
                    .setLocale(locale.languageCode),
              ),
          ]),
          // Ces catégories n'existent que dans l'espace étudiant.
          if (etudiant) ...[
            _Groupe(t('Notifications dans l\'application'), [
              categorie(CategorieNotif.devoirs, Icons.assignment_rounded,
                  t('Nouveaux devoirs')),
              categorie(CategorieNotif.notes, Icons.grade_rounded,
                  t('Publication des notes')),
              categorie(CategorieNotif.messages, Icons.chat_bubble_rounded,
                  t('Nouveaux messages')),
            ]),
            if (ref.watch(planificateurProvider).disponible)
              _Groupe(t('Rappels du téléphone'), [
                _Interrupteur(
                  icone: Icons.alarm_rounded,
                  titre: t('Rappeler les échéances'),
                  detail: t('24 h et 2 h avant la date limite, même '
                      'application fermée. Le rappel disparaît une fois le '
                      'devoir rendu.'),
                  valeur: ref.watch(rappelsActifsProvider),
                  onChange: (v) async {
                    final accepte = await ref
                        .read(rappelsActifsProvider.notifier)
                        .definir(v);
                    if (!accepte && context.mounted) {
                      afficherMessage(
                          context,
                          t('Autorisez les notifications d\'UniTrack dans les '
                              'réglages du téléphone.'),
                          erreur: true);
                    }
                  },
                ),
              ]),
          ],
          if (role == UserRole.etudiant || role == UserRole.enseignant)
            if (etudiant || ref.watch(modeleE5Provider).disponible)
              _Groupe(t('Recherche et révision'), [
                if (ref.watch(modeleE5Provider).disponible)
                  const ReglageRechercheSens(),
                if (etudiant) const ReglageAssistant(),
              ]),
          if (role != null)
            _Groupe(t('Aide'), [
              ListTile(
                leading: const Icon(Icons.support_agent_rounded),
                title: Text(t('Signaler un problème')),
                subtitle:
                    Text(t('Vous voyez ce qui est envoyé avant de confirmer.')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => demanderAide(context),
              ),
            ]),
          _Groupe(t('À propos'), [
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(t('Version')),
              trailing: const Text(versionApplication),
            ),
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(t('Licences')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'UniTrack',
                applicationVersion: versionApplication,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _Groupe extends StatelessWidget {
  final String titre;
  final List<Widget> lignes;
  const _Groupe(this.titre, this.lignes);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TitreSection(titre),
            const SizedBox(height: 8),
            Carte(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final (i, l) in lignes.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  l,
                ],
              ]),
            ),
          ],
        ),
      );
}

class _Interrupteur extends StatelessWidget {
  final IconData icone;
  final String titre;
  final String? detail;
  final bool valeur;
  final ValueChanged<bool> onChange;

  const _Interrupteur({
    required this.icone,
    required this.titre,
    required this.valeur,
    required this.onChange,
    this.detail,
  });

  @override
  Widget build(BuildContext context) => SwitchListTile(
        secondary: Icon(icone),
        title: Text(titre),
        subtitle: detail == null ? null : Text(detail!),
        value: valeur,
        onChanged: onChange,
      );
}
