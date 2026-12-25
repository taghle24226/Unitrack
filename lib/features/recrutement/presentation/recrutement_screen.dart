import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/providers/session_provider.dart';
import '../../charge/domain/charge_enseignants.dart' show dureeTexte;
import '../application/recrutement_providers.dart';
import 'affectation.dart';
import 'commun.dart';
import 'enseignants.dart';
import 'fils.dart';
import 'missions.dart';
import 'offres_etablissement.dart';
import 'opportunites_screen.dart' show OngletsReseau;

/// Espace de recrutement de l'établissement ouvert. Chacun n'y voit que ce que
/// ses droits ouvrent. [affecter] : échange à confier, depuis une alerte.
class RecrutementScreen extends ConsumerStatefulWidget {
  final String? vue, affecter;
  const RecrutementScreen({super.key, this.vue, this.affecter});

  @override
  ConsumerState<RecrutementScreen> createState() => _RecrutementScreenState();
}

class _RecrutementScreenState extends ConsumerState<RecrutementScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.affecter case final fil?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) affecterRecruteurs(context, ref, filId: fil);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final etablissement = ref.watch(etablissementProvider);
    final user = ref.watch(currentUserProvider).valueOrNull;
    final e = etablissement.valueOrNull;
    if (e == null || !e.recrutement || user == null) {
      return PageListe(
        titre: t('Recrutement'),
        accueil: AppRoutes.dashboardScolarite,
        body: VueAsync(
          valeur: etablissement,
          contenu: (_) => const _Fermee(),
        ),
      );
    }
    final onglets = <(String, String, Widget)>[
      if (user.peutUn(const ['recrutement.consulter', 'recrutement.publier']))
        ('bord', t('Vue d\'ensemble'), const _Bord()),
      if (user.peut('recrutement.consulter'))
        (
          'enseignants',
          t('Enseignants disponibles'),
          const OngletEnseignants()
        ),
      if (user.peut('recrutement.publier'))
        ('offres', t('Offres'), const OngletOffresEtablissement()),
      if (user.peut('recrutement.repondre'))
        ('discussions', t('Discussions'), const OngletFils()),
      if (user.peutUn(const ['recrutement.publier', 'membres.gerer']))
        ('missions', t('Missions'), const OngletMissions()),
    ];
    return onglets.isEmpty
        ? PageListe(
            titre: t('Recrutement'),
            accueil: AppRoutes.dashboardScolarite,
            body: EtatVide(
                icone: Icons.group_add_rounded,
                titre: t('Aucun échange à confier'),
                message: t(
                    'Ouvrez une alerte « Échange sans recruteur » pour choisir qui le suit.')))
        : OngletsReseau(
            titre: t('Recrutement'),
            accueil: AppRoutes.dashboardScolarite,
            vue: widget.vue,
            onglets: onglets,
          );
  }
}

/// L'établissement n'a pas encore choisi de participer.
class _Fermee extends ConsumerWidget {
  const _Fermee();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final regle = peutIci(ref, 'parametres.gerer');
    return EtatVide(
      icone: Icons.handshake_outlined,
      titre: t('Le recrutement n\'est pas activé'),
      message: regle
          ? t('Votre établissement pourra publier des offres et recevoir les disponibilités d\'enseignants. Vous pouvez l\'arrêter à tout moment.')
          : t('Une personne qui règle l\'établissement peut l\'activer.'),
      action: regle
          ? BoutonAction(t('Activer le recrutement'),
              () => activerRecrutement(context, ref, true),
              icone: Icons.power_settings_new_rounded, principal: true)
          : null,
    );
  }
}

Future<void> activerRecrutement(
    BuildContext context, WidgetRef ref, bool actif) async {
  if (!actif &&
      !await confirmer(context,
          titre: t('Arrêter le recrutement ?'),
          message: t(
              'Vos offres et vos échanges ne seront plus accessibles. Ils réapparaissent si vous le réactivez. Le reste d\'UniTrack ne change pas.'),
          action: t('Arrêter'),
          danger: true)) {
    return;
  }
  if (context.mounted) {
    await agir(context, ref, 'parametres.recrutement', {'actif': actif},
        actif ? t('Recrutement activé') : t('Recrutement arrêté'));
  }
}

class _Bord extends ConsumerWidget {
  const _Bord();

  @override
  Widget build(BuildContext context, WidgetRef ref) => VueAsync(
        valeur: ref.watch(bordProvider),
        reessayer: () => ref.invalidate(bordProvider),
        contenu: (b) {
          final delai = b.champ('delaiMedianHeures');
          return RefreshIndicator(
            onRefresh: () => ref.refresh(bordProvider.future),
            child: ListView(padding: margesPage(context), children: [
              if (b.entier('urgentes') > 0) ...[
                BandeauInfo(
                    tn(
                        b.entier('urgentes'),
                        '{n} remplacement urgent sans enseignant.',
                        '{n} remplacements urgents sans enseignant.'),
                    icone: Icons.bolt_rounded,
                    couleur: AppColors.danger),
                const SizedBox(height: 14),
              ],
              CarteInfos(titre: t('Besoins et réponses'), lignes: [
                (t('Offres sans enseignant'), '${b.entier('nonCouvertes')}'),
                (
                  t('Candidatures en cours'),
                  '${b.entier('candidaturesEnAttente')}'
                ),
                (
                  t('Messages reçus sans réponse'),
                  '${b.entier('sansReponse')}'
                ),
                (
                  t('Délai habituel de votre réponse'),
                  delai is num
                      ? delai < 1
                          ? t('moins d\'une heure')
                          : t('{n} h', {'n': delai.round()})
                      : t('Pas encore de réponse')
                ),
                (t('Vacataires à valider'), '${b.entier('rattachements')}'),
              ]),
              const SizedBox(height: 14),
              CarteInfos(
                titre: t('Heures de vacation ce mois-ci'),
                lignes: [
                  (t('Prévues'), dureeTexte(b.entier('minutesPlanifiees'))),
                  (
                    t('Assurées et validées'),
                    dureeTexte(b.entier('minutesValidees'))
                  ),
                  (
                    t('Déclarées, à valider'),
                    dureeTexte(b.entier('minutesEnAttente'))
                  ),
                ],
                actions: [
                  OutlinedButton(
                      onPressed: () =>
                          context.ouvrir('${AppRoutes.recrutement}/heures'),
                      child: Text(t('Voir le relevé'))),
                ],
              ),
            ]),
          );
        },
      );
}
