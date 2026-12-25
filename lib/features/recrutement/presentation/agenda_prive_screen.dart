import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/agenda_widgets.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/fiche.dart';
import '../../../services/ics_service.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'fil_actions.dart' show natureTexte;

/// Agenda de l'enseignant, tous établissements réunis. Aucun établissement ne
/// peut l'ouvrir, et l'export ne nomme aucun d'eux.
class AgendaPriveScreen extends ConsumerStatefulWidget {
  const AgendaPriveScreen({super.key});

  @override
  ConsumerState<AgendaPriveScreen> createState() => _AgendaPriveScreenState();
}

class _AgendaPriveScreenState extends ConsumerState<AgendaPriveScreen> {
  int _semaine = 0;

  @override
  Widget build(BuildContext context) {
    final fuseau =
        ref.watch(profilReseauProvider).valueOrNull?.texte('fuseau') ?? '';
    final lieu = lieuDe(fuseau);
    final ici = tz.TZDateTime.from(ref.watch(horlogeProvider)(), lieu);
    final lundi = DateTime(
        ici.year, ici.month, ici.day - (ici.weekday - 1) + 7 * _semaine);
    final dimanche = DateTime(lundi.year, lundi.month, lundi.day + 6);
    final bornes = (
      du: CalendrierUniversitaire.cleJour(lundi),
      au: CalendrierUniversitaire.cleJour(dimanche),
    );
    final valeur = ref.watch(agendaPriveProvider(bornes));
    return PageListe(
      titre: t('Mon agenda privé'),
      accueil: AppRoutes.opportunites,
      actions: [
        Builder(
          builder: (bouton) => IconButton(
            tooltip: t('Exporter les 3 prochains mois'),
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => _exporter(bouton, ici),
          ),
        ),
      ],
      body: ListView(
        padding: margesPage(context, sousBarre: true),
        children: [
          Row(children: [
            IconButton(
                tooltip: t('Semaine précédente'),
                onPressed: () => setState(() => _semaine--),
                icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(textePeriode(bornes.du, bornes.au),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor)),
              ),
            ),
            IconButton(
                tooltip: t('Semaine suivante'),
                onPressed: () => setState(() => _semaine++),
                icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          Text('${heureDe(lieu.name)} · ${t('visible par vous seul')}',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontSize: 12, color: context.textSecondaryColor)),
          const SizedBox(height: 14),
          VueAsync(
            valeur: valeur,
            reessayer: () => ref.invalidate(agendaPriveProvider(bornes)),
            contenu: (r) => _jours(context, r, lieu, bornes.du, bornes.au),
          ),
        ],
      ),
    );
  }

  Widget _jours(
      BuildContext context, Fiche r, tz.Location lieu, String du, String au) {
    final jours = <String, List<Fiche>>{};
    var conflits = 0;
    for (final e in r.fiches('evenements')) {
      final d = e.date('debut');
      if (d == null) continue;
      final cle = CalendrierUniversitaire.cleJour(tz.TZDateTime.from(d, lieu));
      // Le serveur lit un jour de marge de chaque côté.
      if (cle.compareTo(du) < 0 || cle.compareTo(au) > 0) continue;
      (jours[cle] ??= []).add(e);
      if (e.texte('conflit').isNotEmpty) conflits++;
    }
    if (jours.isEmpty) {
      return EtatVide(
          icone: Icons.event_available_rounded,
          titre: t('Rien de prévu cette semaine'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (conflits > 0) ...[
        BandeauInfo(
            t('Certains rendez-vous se chevauchent, ou ne laissent pas le temps du trajet.'),
            icone: Icons.warning_amber_rounded,
            couleur: AppColors.danger),
        const SizedBox(height: 14),
      ],
      for (final MapEntry(key: jour, value: liste) in jours.entries) ...[
        TitreSection(dateLongue(DateTime.parse(jour))),
        const SizedBox(height: 8),
        for (final e in liste) ...[
          _Evenement(e, lieu),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
      ],
    ]);
  }

  Future<void> _exporter(BuildContext context, DateTime ici) async {
    final du = CalendrierUniversitaire.cleJour(ici);
    final au = CalendrierUniversitaire.cleJour(
        DateTime(ici.year, ici.month, ici.day + 90));
    try {
      final r = await ref.read(agendaPriveProvider((du: du, au: au)).future);
      if (!context.mounted) return;
      await partagerIcs(context,
          icsPrive(ref.read(horlogeProvider)(), r.fiches('evenements')));
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, t('Agenda indisponible. Réessayez.'),
            erreur: true);
      }
    }
  }
}

/// Fichier d'agenda qui dit quand, jamais chez qui ni quoi.
String icsPrive(DateTime maintenant, List<Fiche> evenements) =>
    IcsService.rendezVous(maintenant, [
      for (final e in evenements)
        if (e.date('debut') != null && e.date('fin') != null)
          (
            id: 'prive-${e.date('debut')!.millisecondsSinceEpoch}-'
                '${e.date('fin')!.millisecondsSinceEpoch}-${e.texte('nature')}',
            titre: natureTexte(e.texte('nature')),
            debut: e.date('debut')!,
            fin: e.date('fin')!,
          ),
    ]);

class _Evenement extends StatelessWidget {
  final Fiche e;
  final tz.Location lieu;
  const _Evenement(this.e, this.lieu);

  @override
  Widget build(BuildContext context) {
    final nature = e.texte('nature');
    String h(DateTime? d) =>
        d == null ? '' : heure(tz.TZDateTime.from(d, lieu));
    return LigneDonnee(
      icone: switch (nature) {
        'cours' => Icons.menu_book_rounded,
        'examen' => Icons.edit_calendar_rounded,
        'mission' => Icons.assignment_turned_in_outlined,
        _ => Icons.do_not_disturb_on_outlined,
      },
      titre:
          e.texte('libelle').isEmpty ? natureTexte(nature) : e.texte('libelle'),
      detail: [
        valeurLtr('${h(e.date('debut'))} – ${h(e.date('fin'))}'),
        natureTexte(nature),
        if (e.texte('etablissement').isNotEmpty) e.texte('etablissement'),
        if (e.texte('lieu').isNotEmpty) e.texte('lieu'),
        if (e.oui('distance')) t('À distance'),
      ].join(' · '),
      etiquettes: [
        if (e.texte('conflit') == 'double')
          Etiquette(t('Double réservation'), couleur: AppColors.danger),
        if (e.texte('conflit') == 'trajet')
          Etiquette(t('Trajet trop court'), couleur: AppColors.amber),
      ],
      onTap: nature == 'mission'
          ? () => context
              .ouvrir('${AppRoutes.opportunites}/missions/${e.texte('ref')}')
          : null,
    );
  }
}
