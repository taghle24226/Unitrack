import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/utils/dates.dart';

import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/ui.dart';
import '../../models/calendrier_model.dart';
import '../../models/fiche.dart';
import '../../models/user_model.dart';
import '../auth/providers/session_provider.dart';

String libelleSession(String s) =>
    s == 'rattrapage' ? t('Rattrapage') : t('Session normale');

/// Phrase d'un constat du serveur : ce qui gêne un examen, et quand.
String texteConstat(Fiche x, CalendrierUniversitaire c) {
  String h(String champ) =>
      x.date(champ) == null ? '' : heure(c.aHeureLocale(x.date(champ)!));
  final v = {
    'nom': x.texte('libelle'),
    'debut': h('debut'),
    'fin': h('fin'),
    'n': x.entier('minutes'),
    'places': x.entier('places'),
    'effectif': x.entier('effectif'),
  };
  return switch (x.texte('type')) {
    'salle-cours' => t('Salle occupée par le cours {nom} ({debut} – {fin})', v),
    'salle-examen' =>
      t('Salle occupée par l\'examen {nom} ({debut} – {fin})', v),
    'promotion-cours' => t(
        'La promotion a le cours {nom} ({debut} – {fin}). Suspendez les cours de la période dans les réglages.',
        v),
    'promotion-examen' =>
      t('La promotion a déjà l\'examen {nom} ({debut} – {fin})', v),
    'surveillant-cours' =>
      t('Le surveillant enseigne {nom} ({debut} – {fin})', v),
    'surveillant-examen' =>
      t('Le surveillant est déjà à l\'examen {nom} ({debut} – {fin})', v),
    'trajet' => t(
        'Le surveillant vient d\'un autre campus : moins de {n} minutes de trajet autour de {nom}',
        v),
    'indisponible' => t('Le surveillant s\'est déclaré indisponible'),
    'ferie' => x.texte('libelle').isEmpty
        ? t('Ce jour est férié')
        : t('Ce jour est férié : {nom}', v),
    'jour-ferme' => t('L\'établissement est fermé ce jour-là'),
    'places' => t('{effectif} étudiants pour {places} places', v),
    'sans-surveillant' => t('Aucun surveillant n\'est désigné'),
    _ => x.texte('libelle'),
  };
}

/// Examens visibles de la personne connectée, le plus proche d'abord. Un
/// étudiant ne demande que ceux de sa promotion : les règles refusent le reste.
final examensProvider = StreamProvider.autoDispose<List<Fiche>>((ref) {
  final role =
      ref.watch(currentUserProvider.select((u) => u.valueOrNull?.role));
  final promo = ref.watch(promoProvider)?.id ?? '';
  final etudiant = role == UserRole.etudiant;
  if (role == null ||
      ref.watch(institutionIdProvider).isEmpty ||
      (etudiant && promo.isEmpty)) {
    return Stream.value(const []);
  }
  return ref.watch(repositoryProvider).examens(
      depuis: ref.read(horlogeProvider)().subtract(const Duration(days: 400)),
      promoId: etudiant ? promo : '');
});

/// Jour et heures sur l'horloge de l'établissement.
String horaireExamen(Fiche e, WidgetRef ref) {
  final c = ref.read(calendrierProvider);
  final debut = e.date('debut'), fin = e.date('fin');
  if (debut == null || fin == null) return '';
  final d = c.aHeureLocale(debut), f = c.aHeureLocale(fin);
  return '${dateLongue(d)} · ${heure(d)} – ${heure(f)}';
}

class LigneExamen extends ConsumerWidget {
  final Fiche examen;
  final VoidCallback? onTap;
  final Widget? action;

  /// Dans une liste de plusieurs promotions.
  final bool avecPromo;
  const LigneExamen(this.examen,
      {super.key, this.onTap, this.action, this.avecPromo = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = examen;
    return LigneDonnee(
      icone: Icons.edit_calendar_rounded,
      titre: e.texte('matiere'),
      detail: [
        horaireExamen(e, ref),
        e.texte('salle'),
        if (avecPromo) e.texte('promoId').replaceAll('_', ' '),
        e.texte('groupe'),
      ].where((x) => x.isNotEmpty).join(' · '),
      etiquettes: [
        if (e.oui('annule'))
          Etiquette(t('Annulé'), couleur: AppColors.danger)
        else if (!e.oui('visible'))
          Etiquette(t('Brouillon'), couleur: AppColors.textHint)
        else if (e.texte('session') == 'rattrapage')
          Etiquette(t('Rattrapage'), couleur: AppColors.amber),
      ],
      action: action,
      onTap: onTap,
    );
  }
}

/// Prochains examens, au-dessus d'un planning. Rien s'il n'y en a pas.
/// [matieres] : seulement celles-ci, pour un enseignant, avec ses surveillances.
class ExamensAVenir extends ConsumerWidget {
  final Set<String>? matieres;

  /// Limite à ce jour, sur l'horloge de l'établissement.
  final DateTime? jour;
  const ExamensAVenir({super.key, this.matieres, this.jour});

  bool _leJour(Fiche e, WidgetRef ref) {
    final j = jour, debut = e.date('debut');
    if (j == null || debut == null) return j == null;
    final d = ref.read(calendrierProvider).aHeureLocale(debut);
    return (d.year, d.month, d.day) == (j.year, j.month, j.day);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final maintenant = ref.watch(horlogeProvider)();
    final uid = ref.watch(currentUserProvider).valueOrNull?.uid;
    final liste = [
      for (final e in ref.watch(examensProvider).valueOrNull ?? const <Fiche>[])
        if (e.oui('visible') &&
            _leJour(e, ref) &&
            (e.date('fin')?.isAfter(maintenant) ?? false) &&
            (matieres == null ||
                matieres!.contains(e.texte('matiereId')) ||
                e.texte('surveillantId') == uid))
          e,
    ];
    if (liste.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TitreSection(jour == null ? t('Examens à venir') : t('Examens')),
      const SizedBox(height: 10),
      for (final e in liste.take(8)) ...[
        LigneExamen(e),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 12),
    ]);
  }
}
