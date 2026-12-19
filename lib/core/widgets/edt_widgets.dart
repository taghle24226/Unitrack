import 'package:flutter/material.dart';

import '../../models/seance.dart';
import '../constants/app_colors.dart';
import 'ui.dart';

/// Sélecteur du lundi au vendredi, avec le nombre de séances par jour.
class SelecteurJours extends StatelessWidget {
  final int jour;
  final ValueChanged<int> onChange;
  final Semaine semaine;
  final LinearGradient gradient;

  const SelecteurJours({
    super.key,
    required this.jour,
    required this.onChange,
    required this.semaine,
    this.gradient = AppColors.primaryGradient,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.borderColor),
        ),
        child: Row(
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(child: _jour(context, i, semaine[i]?.length ?? 0)),
          ],
        ),
      );

  Widget _jour(BuildContext context, int i, int nombre) {
    final choisi = jour == i;
    final aujourdhui = i == DateTime.now().weekday - 1;
    final encre = choisi ? Colors.white : context.textPrimaryColor;
    return Semantics(
      button: true,
      selected: choisi,
      label:
          '${SemaineType.joursComplets[i]}, $nombre séance${nombre > 1 ? 's' : ''}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onChange(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            gradient: choisi ? gradient : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(SemaineType.jours[i],
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      decoration: aujourdhui ? TextDecoration.underline : null,
                      decorationColor: encre,
                      color: encre)),
              const SizedBox(height: 2),
              Text(nombre == 0 ? '–' : '$nombre',
                  style: TextStyle(
                      fontSize: 11,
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
  Widget build(BuildContext context) => Row(
        children: [
          const Icon(Icons.calendar_today_rounded,
              size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(SemaineType.joursComplets[jour],
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor)),
          const SizedBox(width: 8),
          Flexible(
            child: Text('$nombre séance${nombre > 1 ? 's' : ''}',
                overflow: TextOverflow.ellipsis,
                style:
                    TextStyle(fontSize: 12, color: context.textSecondaryColor)),
          ),
          if (action != null) ...[const Spacer(), action!],
        ],
      );
}

class CarteSeance extends StatelessWidget {
  final Seance seance;
  final Widget? action;
  const CarteSeance({super.key, required this.seance, this.action});

  @override
  Widget build(BuildContext context) {
    final couleur =
        AppColors.moduleColors[seance.colorIdx % AppColors.moduleColors.length];
    final encre = context.encre(couleur);
    return Carte(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      bordure: couleur.withAlpha(70),
      child: Row(
        children: [
          Column(
            children: [
              Text(seance.heure,
                  style: TextStyle(
                      color: encre, fontWeight: FontWeight.w800, fontSize: 14)),
              Container(
                  width: 2,
                  height: 18,
                  color: couleur.withAlpha(90),
                  margin: const EdgeInsets.symmetric(vertical: 3)),
              Text(seance.fin,
                  style: TextStyle(
                      color: context.textSecondaryColor, fontSize: 12)),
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
                        fontSize: 14,
                        color: context.textPrimaryColor)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.room_rounded,
                        size: 13, color: context.textHintColor),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(seance.salle,
                          style: TextStyle(
                              fontSize: 12, color: context.textSecondaryColor)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Etiquette(seance.type, couleur: couleur),
          if (action != null) action!,
        ],
      ),
    );
  }
}
