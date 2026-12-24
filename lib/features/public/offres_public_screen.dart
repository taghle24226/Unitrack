import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/libelles.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import 'dossiers.dart';

final offresPubliquesProvider = FutureProvider.autoDispose<Fiche>((ref) async =>
    Fiche.reponse(await ref.watch(backendProvider).appeler('public.offres')));

/// Présentation des offres aux établissements. Aucun prix n'y figure : un
/// étudiant peut ouvrir cette page, et le tarif dépend du devis.
class OffresPublicScreen extends ConsumerWidget {
  const OffresPublicScreen({super.key});

  Future<void> _demander(
      BuildContext context, WidgetRef ref, String type, Fiche offre) async {
    final r = await ouvrirFormulaire(
      context,
      titre: switch (type) {
        'essai' => t('Demander un essai'),
        'demonstration' => t('Demander une démonstration'),
        _ => t('Demander un devis'),
      },
      message: t(
          'Offre {nom}. Seul l\'établissement paie : rien n\'est demandé aux étudiants ni aux enseignants.',
          {'nom': offre.texte('nom')}),
      champs: (_) => [
        ChampTexte('etablissement', t('Nom de l\'établissement'), max: 150),
        ChampTexte('sigle', t('Sigle'), requis: false, max: 20),
        ChampChoix('statutJuridique', t('Statut'),
            initiale: 'public',
            options: [
              ('public', t('Établissement public')),
              ('prive', t('Établissement privé')),
            ]),
        ChampTexte('contact', t('Votre nom'), max: 100),
        ChampTexte('email', t('Email professionnel'), email: true),
        ChampTexte('telephone', t('Téléphone'), requis: false, max: 30),
        ChampTexte('pays', t('Pays'), initiale: 'Mauritanie', max: 60),
        ChampTexte('ville', t('Ville'), max: 80),
        ChampNombre('etudiants', t('Nombre d\'étudiants'), min: 1),
        ChampNombre('campus', t('Nombre de campus'),
            initiale: 1, min: 1, max: 1000),
        ChampTexte('message', t('Précisions'),
            requis: false, max: 2000, lignes: 4),
      ],
      bouton: t('Envoyer la demande'),
      action: 'public.demande',
      donnees: (v) => {
        ...v,
        'type': type,
        'offreId': offre.id,
        'langue': Langue.courante,
      },
    );
    if (r == null || !context.mounted) return;
    final dossier = (id: '${r['demandeId']}', cle: '${r['suivi']}');
    await ref.read(dossiersProvider.notifier).garder(dossier);
    if (context.mounted) context.go(adresseDossier(dossier));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dossiers = ref.watch(dossiersProvider);
    return Scaffold(
      appBar: barreApp(t('UniTrack pour les établissements'),
          accueil: AppRoutes.splash),
      body: VueAsync(
        valeur: ref.watch(offresPubliquesProvider),
        reessayer: () => ref.invalidate(offresPubliquesProvider),
        contenu: (f) {
          final offres = f.fiches('offres');
          return ListView(
            padding: margesPage(context, haut: 12, colonne: 1040),
            children: [
              if (f.oui('demonstration')) ...[
                BandeauInfo(t(
                    'Démonstration locale : aucune somme réelle, aucun message envoyé.')),
                const SizedBox(height: 16),
              ],
              Text(t('Un espace indépendant pour votre établissement'),
                  style: TextStyle(
                      fontSize: 26,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor)),
              const SizedBox(height: 8),
              Text(t('Notes, plannings, travaux et vie étudiante, avec vos propres formations, votre calendrier et votre barème. Le tarif est établi par devis, selon vos effectifs et vos services.'),
                  style: TextStyle(
                      height: 1.5, color: context.textSecondaryColor)),
              const SizedBox(height: 20),
              for (final d in dossiers) ...[
                Carte(
                  onTap: () => context.ouvrir(adresseDossier(d)),
                  child: Row(children: [
                    Icon(Icons.folder_open_rounded, color: context.accent),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(t('Reprendre le suivi de ma demande'),
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: context.textPrimaryColor))),
                    Icon(Icons.chevron_right_rounded,
                        color: context.textHintColor),
                  ]),
                ),
                const SizedBox(height: 12),
              ],
              if (offres.isEmpty)
                EtatVide(
                    icone: Icons.sell_rounded,
                    titre: t('Aucune offre ouverte pour le moment')),
              LayoutBuilder(builder: (context, c) {
                final n = c.maxWidth >= 860 ? offres.length.clamp(1, 3) : 1;
                return Wrap(spacing: 14, runSpacing: 14, children: [
                  for (final o in offres)
                    SizedBox(
                      width: (c.maxWidth - 14 * (n - 1)) / n,
                      child: _Offre(o,
                          demander: (type) => _demander(context, ref, type, o)),
                    ),
                ]);
              }),
            ],
          );
        },
      ),
    );
  }
}

class _Offre extends StatelessWidget {
  final Fiche o;
  final void Function(String type) demander;
  const _Offre(this.o, {required this.demander});

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TitreSection(o.texte('nom')),
            if (o.texte('description').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(o.texte('description'),
                  style: TextStyle(
                      height: 1.45, color: context.textSecondaryColor)),
            ],
            const SizedBox(height: 14),
            for (final x in [
              t('Notes, travaux, plannings, absences et bulletins'),
              t('Application en français, arabe et anglais'),
              tn(o.entier('campus'), '{n} campus inclus', '{n} campus inclus'),
              for (final m in o.textes('modules')) libelleModule(m),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_rounded, size: 18, color: context.accent),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(x,
                            style: TextStyle(color: context.textPrimaryColor))),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: () => demander('devis'),
                child: Text(t('Demander un devis'))),
            const SizedBox(height: 8),
            OutlinedButton(
                onPressed: () => demander('demonstration'),
                child: Text(t('Demander une démonstration'))),
            if (o.oui('essai')) ...[
              const SizedBox(height: 4),
              TextButton(
                  onPressed: () => demander('essai'),
                  child: Text(t('Demander un essai'))),
            ],
          ],
        ),
      );
}
