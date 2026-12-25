import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/promo.dart';
import '../../models/seance.dart';
import '../../services/agenda.dart';
import '../../services/conflits_edt.dart';
import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../utils/dates.dart';
import 'dashboard_widgets.dart';
import 'ui.dart';
import 'verre.dart';

/// « Cours » désigne ici une séance, pas un document de cours : l'anglais et
/// l'arabe ont deux mots différents.
String typeSeance(String type) =>
    type == 'Cours' && Langue.courante != 'fr' ? t('Cours magistral') : t(type);

String _seances(int n) => tn(n, '{n} séance', '{n} séances');

/// Prochaine séance d'un accueil, ou un état vide utile.
class CarteProchaineSeance extends ConsumerWidget {
  final AsyncValue<SeancePrevue?> valeur;
  final String titre, vide;
  final VoidCallback onTap;
  final List<Widget> actions;

  const CarteProchaineSeance({
    super.key,
    required this.valeur,
    required this.titre,
    required this.vide,
    required this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!valeur.hasValue) {
      return CarteHeros(
        surtitre: titre,
        icone: Icons.schedule_rounded,
        titre: valeur.hasError ? t('Chargement impossible') : '…',
        onTap: valeur.hasError ? onTap : null,
      );
    }
    final s = valeur.value;
    if (s == null) {
      return CarteHeros(
        surtitre: titre,
        icone: Icons.event_available_rounded,
        titre: vide,
        details: [(Icons.calendar_month_rounded, t('Voir la semaine'))],
        onTap: onTap,
      );
    }
    final maintenant = ref.read(horlogeProvider)();
    final enCours = s.enCours(maintenant);
    return CarteHeros(
      surtitre: enCours
          ? t('En cours, jusqu\'à {heure}', {'heure': s.seance.fin})
          : '$titre · ${dansCombien(s.debut, maintenant)}',
      icone: enCours ? Icons.play_circle_rounded : Icons.schedule_rounded,
      titre: s.seance.matiere,
      details: [
        (Icons.access_time_rounded, '${s.seance.heure} – ${s.seance.fin}'),
        if (s.seance.salle.isNotEmpty) (Icons.room_rounded, s.seance.salle),
        (Icons.category_rounded, typeSeance(s.seance.type)),
      ],
      onTap: onTap,
      actions: actions,
    );
  }
}

// ── Conflits ──────────────────────────────────────────────────────────────────

String _promo(String id) => Promo.depuisId(id)?.label ?? id;

String titreConflit(ConflitEdt c) => switch (c.type) {
      TypeConflit.salle =>
        t('Salle {salle} demandée deux fois', {'salle': c.ressource}),
      TypeConflit.enseignant =>
        t('{nom} attendu à deux endroits', {'nom': c.ressource}),
      TypeConflit.promotion => t('{promo} a deux séances en même temps',
          {'promo': _promo(c.ressource)}),
    };

String detailConflit(ConflitEdt c) {
  String seance(Occupation o) =>
      '${o.seance.matiere} (${_promo(o.promoId)}, ${o.seance.heure} – ${o.seance.fin})';
  return t('{jour} : {a} et {b}',
      {'jour': nomJour(c.a.jour), 'a': seance(c.a), 'b': seance(c.b)});
}

// ── Semaine ───────────────────────────────────────────────────────────────────

/// Jours ouvrés de l'établissement, avec le nombre de séances. Un jour fermé
/// reste affiché tant qu'il a des séances : aucune n'est cachée.
class SelecteurJours extends ConsumerWidget {
  final int jour;
  final ValueChanged<int> onChange;
  final Semaine semaine;

  const SelecteurJours({
    super.key,
    required this.jour,
    required this.onChange,
    required this.semaine,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ouvres = ref.watch(calendrierProvider).joursOuvres;
    final aujourdhui = ref.watch(maintenantLocalProvider)().weekday - 1;
    return Carte(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            if (ouvres.contains(i) || i == jour || semaine[i]!.isNotEmpty)
              Expanded(
                  child:
                      _jour(context, i, semaine[i]!.length, i == aujourdhui)),
        ],
      ),
    );
  }

  Widget _jour(BuildContext context, int i, int nombre, bool aujourdhui) {
    final choisi = jour == i;
    final encre = choisi ? Colors.white : context.textPrimaryColor;
    return Semantics(
      button: true,
      selected: choisi,
      label: '${nomJour(i)}, ${_seances(nombre)}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onChange(i),
        child: AnimatedContainer(
          duration: dureeAnimation(context, 180),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: context.accentFond.withAlpha(choisi ? 255 : 0),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(nomJourCourt(i),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        decoration:
                            aujourdhui ? TextDecoration.underline : null,
                        decorationColor: encre,
                        color: encre)),
              ),
              const SizedBox(height: 2),
              Text(nombre == 0 ? '–' : '$nombre',
                  style: TextStyle(
                      fontSize: 12,
                      color:
                          choisi ? Colors.white : context.textSecondaryColor)),
            ],
          ),
        ),
      ),
    );
  }
}

class TitreJour extends StatelessWidget {
  final int jour;
  final int nombre;
  final Widget? action;
  const TitreJour(
      {super.key, required this.jour, required this.nombre, this.action});

  @override
  Widget build(BuildContext context) =>
      TitreSection('${nomJour(jour)} · ${_seances(nombre)}', action: action);
}

class CarteSeance extends StatelessWidget {
  final Seance seance;
  final Widget? action;
  final VoidCallback? onTap;
  final bool enCours;

  /// Premier conflit à signaler pour cette séance.
  final String? alerte;

  const CarteSeance(
      {super.key,
      required this.seance,
      this.action,
      this.onTap,
      this.enCours = false,
      this.alerte});

  @override
  Widget build(BuildContext context) {
    final couleur =
        AppColors.moduleColors[seance.colorIdx % AppColors.moduleColors.length];
    final encre = context.encre(couleur);
    return Carte(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      bordure: alerte != null
          ? AppColors.danger
          : enCours
              ? context.accent
              : null,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Column(
                children: [
                  Text(seance.heure,
                      style: TextStyle(
                          color: encre,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontSize: 14)),
                  Container(
                      width: 2,
                      height: 18,
                      color: couleur.withAlpha(90),
                      margin: const EdgeInsets.symmetric(vertical: 3)),
                  Text(seance.fin,
                      style: TextStyle(
                          color: context.textSecondaryColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontSize: 12)),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(seance.matiere,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: context.textPrimaryColor)),
                    if (seance.exceptionnelle)
                      Text(
                          t('Exceptionnelle, le {date}', {
                            'date': dateCourte(DateTime.parse(seance.date))
                          }),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.encre(AppColors.indigo))),
                    if (seance.groupe.isNotEmpty)
                      Text(t('Groupe {nom}', {'nom': seance.groupe}),
                          style: TextStyle(
                              fontSize: 12, color: context.textSecondaryColor)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.room_rounded,
                            size: 14, color: context.textHintColor),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(seance.salle,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: context.textSecondaryColor)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Etiquette(enCours ? t('En cours') : typeSeance(seance.type),
                  couleur: enCours ? context.accentFond : couleur),
              if (action != null) action!,
            ],
          ),
          if (alerte != null) ...[
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.warning_amber_rounded,
                  size: 16, color: context.encre(AppColors.danger)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(alerte!,
                    style: TextStyle(
                        fontSize: 13, color: context.encre(AppColors.danger))),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}
