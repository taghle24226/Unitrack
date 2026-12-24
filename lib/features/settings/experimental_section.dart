import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/assistant_provider.dart';
import '../../core/providers/recherche_provider.dart';
import '../../core/widgets/ui.dart';
import '../../services/auth_service.dart';

/// Recherche par le sens : interrupteur, téléchargement et suppression du
/// modèle.
class ReglageRechercheSens extends ConsumerWidget {
  const ReglageRechercheSens({super.key});

  Future<void> _basculer(
      BuildContext context, WidgetRef ref, bool actif) async {
    final prefs = ref.read(experimentalProvider.notifier);
    if (!actif) return prefs.definir(sens: false);
    if (await ref.read(e5InstalleProvider.future)) {
      return prefs.definir(sens: true);
    }
    if (!context.mounted) return;
    final mo = (ref.read(modeleE5Provider).octets / 1e6).round();
    if (!await confirmer(
      context,
      titre: t('Télécharger le modèle ?'),
      message: t(
          '{n} Mo depuis huggingface.co, de préférence en Wi-Fi. Vos cours et '
          'vos recherches restent sur l\'appareil.',
          {'n': mo}),
      action: t('Télécharger'),
    )) {
      return;
    }
    try {
      await ref.read(installationE5Provider.notifier).installer();
    } catch (e) {
      if (context.mounted) {
        afficherMessage(
            context, '${t('Téléchargement interrompu.')} ${messageErreur(e)}',
            erreur: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final part = ref.watch(installationE5Provider);
    final installe = ref.watch(e5InstalleProvider).valueOrNull ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.travel_explore_rounded),
          title: Text(t('Recherche par le sens')),
          subtitle: Text(t('Expérimental. Retrouve un passage même avec '
              'd\'autres mots ou dans une autre langue.')),
          value: installe && ref.watch(experimentalProvider).sens,
          onChanged: part != null ? null : (v) => _basculer(context, ref, v),
        ),
        if (part != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(children: [
              LinearProgressIndicator(
                  value: part, semanticsLabel: t('Téléchargement')),
              const SizedBox(height: 6),
              Text('${(part * 100).round()} %',
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondaryColor)),
            ]),
          )
        else if (installe)
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded),
            title: Text(t('Supprimer le modèle')),
            onTap: () => ref.read(installationE5Provider.notifier).supprimer(),
          ),
      ],
    );
  }
}

/// Assistant de révision, et rédaction par un modèle si un service local est
/// configuré.
class ReglageAssistant extends ConsumerWidget {
  const ReglageAssistant({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(experimentalProvider);
    final prefs = ref.read(experimentalProvider.notifier);
    return Column(children: [
      SwitchListTile(
        secondary: const Icon(Icons.auto_stories_rounded),
        title: Text(t('Assistant de révision')),
        subtitle: Text(t('Réponses, fiches et quiz tirés de vos cours.')),
        value: etat.assistant,
        onChanged: (v) => prefs.definir(assistant: v),
      ),
      if (etat.assistant && ref.watch(serviceRedactionProvider) != null)
        SwitchListTile(
          secondary: const Icon(Icons.auto_awesome_rounded),
          title: Text(t('Rédaction par un modèle')),
          subtitle: Text(t('Expérimental. Utilise le service local de '
              'développement.')),
          value: etat.redaction,
          onChanged: (v) => prefs.definir(redaction: v),
        ),
    ]);
  }
}
