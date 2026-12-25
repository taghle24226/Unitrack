import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../charge/domain/charge_enseignants.dart' show dureeTexte;
import '../domain/reseau.dart';
import 'commun.dart';

// Offre telle que la voient l'enseignant et l'établissement.

String texteOffre(Fiche o) => [
      o.texte('matiere'),
      o.texte('etablissement'),
      o.texte('ville'),
      nomsDisciplines(o),
    ].join(' ');

/// Résumé d'une offre dans une liste.
class LigneOffre extends StatelessWidget {
  final Fiche o;
  final bool cotePublic;
  final String? marque;
  final VoidCallback onTap;
  const LigneOffre(this.o,
      {super.key, required this.onTap, this.cotePublic = true, this.marque});

  @override
  Widget build(BuildContext context) {
    final limite = o.date('limite');
    final urgente = o.texte('type') == 'remplacement';
    return LigneDonnee(
      icone: urgente ? Icons.bolt_rounded : Icons.work_outline_rounded,
      titre: o.texte('matiere'),
      detail: [
        if (cotePublic) o.texte('etablissement') else nomsDisciplines(o),
        if (o.texte('campus').isNotEmpty) o.texte('campus'),
        libelleModalite(o.texte('modalite')),
        textePeriode(o.texte('du'), o.texte('au')),
      ].join(' · '),
      etiquettes: [
        if (!cotePublic)
          Etiquette(
              o.oui('modele')
                  ? t('Modèle')
                  : libelleStatutOffre(o.texte('statut')),
              couleur: couleurStatut(o.texte('statut'))),
        if (urgente) Etiquette(t('Urgent'), couleur: AppColors.danger),
        if (marque == 'sauvegardee')
          Etiquette(t('Sauvegardée'), couleur: AppColors.amber),
        if (marque == 'refusee')
          Etiquette(t('Écartée'), couleur: AppColors.textHint),
        if (cotePublic && limite != null)
          Etiquette(t('jusqu\'au {date}', {'date': jourInstant(limite)}),
              couleur: AppColors.indigo),
        if (!cotePublic && o.entier('reponses') > 0)
          Etiquette(tn(o.entier('reponses'), '{n} réponse', '{n} réponses'),
              couleur: AppColors.primary),
      ],
      onTap: onTap,
    );
  }
}

/// Toutes les conditions d'une offre.
List<Widget> detailOffre(Fiche o) => [
      CarteInfos(titre: t('La mission'), lignes: [
        (t('Établissement'), o.texte('etablissement')),
        (t('Campus'), o.texte('campus')),
        (t('Type'), libelleTypeOffre(o.texte('type'))),
        (t('Disciplines'), nomsDisciplines(o)),
        (t('Niveaux'), o.textes('niveaux').map(libelleNiveau).join(', ')),
        (t('Façon d\'enseigner'), libelleModalite(o.texte('modalite'))),
        (
          t('Lieu'),
          [o.texte('lieu'), o.texte('ville')]
              .where((x) => x.isNotEmpty)
              .join(', ')
        ),
        (t('Langues'), o.textes('langues').map(libelleLangue).join(', ')),
        (
          t('Volume'),
          [
            if (o.entier('volumeHebdo') > 0)
              t('{duree} par semaine',
                  {'duree': dureeTexte(o.entier('volumeHebdo'))}),
            if (o.entier('volumeTotal') > 0)
              t('{duree} au total',
                  {'duree': dureeTexte(o.entier('volumeTotal'))}),
          ].join(' · ')
        ),
        (
          t('Rémunération'),
          remuneration(o).isEmpty ? t('Non précisée') : remuneration(o)
        ),
        (t('Réponse avant le'), jourOu(o.date('limite'))),
        (t('Pièces souhaitées'), o.textes('pieces').join(', ')),
      ]),
      CarteInfos(titre: t('Horaires'), lignes: lignesHoraires(o)),
      if (o.texte('details').isNotEmpty)
        Carte(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TitreSection(t('Détails')),
              const SizedBox(height: 8),
              TexteLibre(o.texte('details')),
            ],
          ),
        ),
    ];
