import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/user_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../utils/libelles.dart';
import 'dashboard_widgets.dart';
import 'note_widgets.dart';
import 'ui.dart';

typedef ActionProfil = ({
  IconData icone,
  String label,
  Color couleur,
  String route
});

/// Page de profil commune aux trois rôles.
class PageProfil extends ConsumerWidget {
  final String accueil;
  final LinearGradient gradient;
  final List<String> Function(UserModel) badges;
  final List<Widget> chiffres;
  final List<(String, String)> Function(UserModel) infos;
  final List<ActionProfil> actions;

  /// Section propre au rôle, entre les chiffres et les informations.
  final Widget? section;

  const PageProfil({
    super.key,
    required this.accueil,
    required this.gradient,
    required this.badges,
    required this.chiffres,
    required this.actions,
    this.infos = _aucune,
    this.section,
  });

  static List<(String, String)> _aucune(UserModel _) => const [];

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar:
            barreApp(t('Mon profil'), accueil: accueil, verre: true, actions: [
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: t('Paramètres'),
            onPressed: () => context.ouvrir(AppRoutes.settings),
          ),
        ]),
        body: VueAsync(
          valeur: ref.watch(currentUserProvider),
          reessayer: () => relireSession(ref),
          contenu: (user) => user == null
              ? const SizedBox.shrink()
              : ListView(
                  padding: margesPage(context, sousBarre: true),
                  children: [
                    _entete(user),
                    const SizedBox(height: 16),
                    Row(children: [
                      for (final (i, c) in chiffres.indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        c,
                      ],
                    ]),
                    if (section != null) ...[
                      const SizedBox(height: 16),
                      section!
                    ],
                    const SizedBox(height: 16),
                    SectionProfil(
                      titre: t('Informations'),
                      enfants: [
                        for (final (label, valeur) in [
                          (t('Prénom'), user.prenom),
                          (t('Nom'), user.nom),
                          (t('Email'), user.email),
                          (
                            t('Établissement'),
                            ref.watch(etablissementProvider
                                .select((e) => e.valueOrNull?.nom ?? ''))
                          ),
                          (t('Année'), ref.watch(anneeEnCoursProvider)),
                          (t('Rôle'), libellesRoles(user.roles)),
                          ...infos(user),
                        ])
                          _Info(label, valeur.isEmpty ? '—' : valeur),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SectionProfil(
                      titre: t('Actions'),
                      enfants: [
                        for (final a in [
                          ...actions,
                          (
                            icone: Icons.swap_horiz_rounded,
                            label: t('Changer d\'établissement'),
                            couleur: context.accentFond,
                            route: AppRoutes.etablissements,
                          ),
                          (
                            icone: Icons.settings_rounded,
                            label: t('Paramètres de l\'application'),
                            couleur: context.accentFond,
                            route: AppRoutes.settings,
                          ),
                        ])
                          ListTile(
                            leading: Icon(a.icone, color: a.couleur, size: 20),
                            title: Text(a.label,
                                style: const TextStyle(fontSize: 14)),
                            trailing: Icon(Icons.chevron_right_rounded,
                                color: context.textHintColor, size: 20),
                            onTap: () => context.ouvrir(a.route),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () => seDeconnecter(context, ref),
                      icon: const Icon(Icons.logout_rounded),
                      label: Text(t('Se déconnecter'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.encre(AppColors.danger),
                        side: const BorderSide(color: AppColors.danger),
                      ),
                    ),
                  ],
                ),
        ),
      );

  Widget _entete(UserModel user) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
            gradient: gradient, borderRadius: BorderRadius.circular(20)),
        child: Column(
          children: [
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(35),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withAlpha(90), width: 2),
              ),
              child: Text(Avatar.initiales(user.nomComplet),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 26)),
            ),
            const SizedBox(height: 12),
            Text(user.nomComplet,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 20)),
            const SizedBox(height: 4),
            Text(user.email,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final b in badges(user).where((b) => b.isNotEmpty))
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(35),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(b,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ],
        ),
      );
}

class SectionProfil extends StatelessWidget {
  final String titre;
  final List<Widget> enfants;
  const SectionProfil({super.key, required this.titre, required this.enfants});

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: TitreSection(titre),
            ),
            ...enfants,
          ],
        ),
      );
}

class _Info extends StatelessWidget {
  final String label, valeur;
  const _Info(this.label, this.valeur);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    TextStyle(fontSize: 13, color: context.textSecondaryColor)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(valeur,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimaryColor)),
            ),
          ],
        ),
      );
}
