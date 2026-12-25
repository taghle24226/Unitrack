import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import 'commun.dart';

String _apercuDernier(Fiche f) => switch (f.texte('dernierType')) {
      'cv' => t('CV partagé'),
      'proposition' => t('Proposition d\'horaires'),
      'entretien' => t('Proposition d\'entretien'),
      'systeme' => t('Échange mis à jour'),
      _ => t('Message'),
    };

int _nonLus(Fiche f, Map<String, int> lus) =>
    f.entier('messages') - (lus[f.id] ?? 0);

/// Discussions suivies, sur l'accueil de la scolarité.
class SectionRecrutement extends ConsumerWidget {
  const SectionRecrutement({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lus = ref.watch(lusProvider).valueOrNull ?? const <String, int>{};
    final fils = ref
        .watch(listeReseauProvider(ListeReseau.filsEtablissement))
        .whenData((x) => [
              for (final f in x.elements)
                if (['demande', 'ouvert'].contains(f.texte('statut'))) f,
            ]);
    final nouveaux = [
      for (final f in fils.valueOrNull ?? const <Fiche>[])
        if (_nonLus(f, lus) > 0) f,
    ];
    return SectionAccueil<Fiche>(
      titre: t('Recrutement'),
      compteur: nouveaux.length,
      onLien: () => context.ouvrir(AppRoutes.recrutement),
      valeur: fils,
      iconeVide: Icons.handshake_outlined,
      vide: t('Aucune discussion avec un enseignant pour le moment.'),
      ligne: (f) => LigneAccueil(
        icone: Icons.forum_outlined,
        couleur: _nonLus(f, lus) > 0 ? AppColors.primary : AppColors.textHint,
        titre: autrePartie(f, Cote.etablissement),
        detail: [f.texte('titre'), _apercuDernier(f)]
            .where((x) => x.isNotEmpty)
            .join(' · '),
        onTap: () => context.ouvrir('${AppRoutes.recrutement}/fils/${f.id}'),
      ),
    );
  }
}

/// Boîte de réception du recrutement, à part des discussions de cours.
class OngletFils extends ConsumerWidget {
  const OngletFils({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cote = ref.watch(coteProvider);
    final lus = ref.watch(lusProvider).valueOrNull ?? const <String, int>{};
    int nonLus(Fiche f) => _nonLus(f, lus);
    return ListeOnglet(
      liste: cote.recrute ? ListeReseau.filsEtablissement : ListeReseau.mesFils,
      cle: 'fils-${cote.name}',
      texte: (f) => '${f.texte('titre')} ${autrePartie(f, cote)}',
      filtres: [
        Filtre(
            'statut',
            t('État'),
            [
              ('nonlu', t('Non lus')),
              ('demande', t('Demandes de contact')),
              ('ouvert', t('En cours')),
              ('clos', t('Terminés')),
            ],
            (f, v) => switch (v) {
                  'nonlu' => nonLus(f) > 0,
                  'clos' => !['demande', 'ouvert'].contains(f.texte('statut')),
                  _ => f.texte('statut') == v,
                }),
      ],
      ligne: (context, f) {
        final n = nonLus(f);
        return LigneDonnee(
          avatar: Avatar(autrePartie(f, cote)),
          titre: autrePartie(f, cote),
          detail: [
            if (f.texte('titre').isNotEmpty) f.texte('titre'),
            _apercuDernier(f),
            if (f.date('dernierLe') case final d?) dateMessage(d),
          ].join(' · '),
          etiquettes: [
            if (f.texte('statut') == 'demande')
              Etiquette(t('Demande de contact'), couleur: AppColors.amber),
            if (!['demande', 'ouvert'].contains(f.texte('statut')))
              Etiquette(t('Terminé'), couleur: AppColors.textHint),
            if (n > 0)
              Etiquette(tn(n, '{n} non lu', '{n} non lus'),
                  couleur: AppColors.primary),
          ],
          onTap: () => context.ouvrir('${racineDe(cote)}/fils/${f.id}'),
        );
      },
      vide: EtatVide(
        icone: Icons.forum_outlined,
        titre: t('Aucune discussion'),
        message: cote.recrute
            ? t('Contactez un enseignant disponible, ou attendez les réponses à vos offres.')
            : t('Répondez à une offre, ou attendez qu\'un établissement vous contacte.'),
      ),
    );
  }
}
