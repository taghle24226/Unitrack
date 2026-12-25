import '../../../models/calendrier_model.dart';
import '../../../models/fiche.dart';
import '../../../models/matiere_model.dart';
import '../../../models/seance.dart';
import '../../../services/agenda.dart';

/// Une séance du planning, à une date, avec ce que l'enseignant en a dit.
class SeanceTenue {
  final String promoId;
  final SeancePrevue prevue;
  final Fiche? declaration;
  const SeanceTenue(this.promoId, this.prevue, this.declaration);

  Seance get seance => prevue.seance;
  String get jour => CalendrierUniversitaire.cleJour(prevue.debut);

  /// Même identifiant que le serveur (functions/src/pedagogie/heures.ts).
  static String cle(String jour, String promoId, String seanceId) =>
      '${jour}_${promoId}_${seanceId.replaceAll(RegExp(r'[^\w-]'), '')}';
}

/// Heures d'un enseignant sur une période. Les natures ne se mélangent pas :
/// planifié n'est pas assuré, et ce qui n'est pas déclaré reste inconnu.
class BilanHeures {
  final int planifiees, assurees, annulees, nonDeclarees, vacations;
  final int surveillances, aValider;

  /// Obligation connue de l'établissement, `null` si elle n'est pas renseignée.
  final int? contrat;

  /// `semaine`, `semestre` ou `annee`.
  final String periodeContrat;

  /// `permanent`, `vacataire`, ou vide si rien n'est renseigné.
  final String statut;
  final List<SeanceTenue> seances;

  const BilanHeures({
    this.planifiees = 0,
    this.assurees = 0,
    this.annulees = 0,
    this.nonDeclarees = 0,
    this.vacations = 0,
    this.surveillances = 0,
    this.aValider = 0,
    this.contrat,
    this.periodeContrat = 'annee',
    this.statut = '',
    this.seances = const [],
  });

  /// Minutes couvertes, un moment partagé ne comptant qu'une fois : deux
  /// promotions réunies dans la même salle font un seul cours.
  static int minutes(Iterable<(DateTime, DateTime)> plages) {
    final l = [...plages]..sort((a, b) => a.$1.compareTo(b.$1));
    var total = 0;
    DateTime? fini;
    for (final (debut, fin) in l) {
      final de = fini != null && fini.isAfter(debut) ? fini : debut;
      if (!fin.isAfter(de)) continue;
      total += fin.difference(de).inMinutes;
      fini = fin;
    }
    return total;
  }

  /// [du] compris, [au] exclu, en jours de l'établissement.
  static BilanHeures calculer({
    required String uid,
    required Map<String, Semaine> semaines,
    required Iterable<MatiereModel> matieres,
    required CalendrierUniversitaire calendrier,
    required DateTime du,
    required DateTime au,
    required DateTime maintenant,
    Iterable<Fiche> heures = const [],
    Iterable<Fiche> examens = const [],
    Fiche? obligation,
  }) {
    final miennes = {
      for (final m in matieres)
        if (m.enseignantId == uid) m.id,
    };
    final declarees = {
      for (final h in heures)
        if (h.texte('uid') == uid) h.id: h,
    };
    final seances = <SeanceTenue>[];
    for (var jour = calendrier.jour(du);
        jour.isBefore(au);
        jour = calendrier.jour(jour, 1)) {
      final dedans = calendrier.enSemestre(jour);
      for (final e in semaines.entries) {
        for (final s in Agenda.seances(e.value, jour, calendrier)) {
          if (!miennes.contains(s.seance.matiereId)) continue;
          if (!dedans && !s.seance.exceptionnelle) continue;
          seances.add(SeanceTenue(
              e.key,
              s,
              declarees[SeanceTenue.cle(
                  CalendrierUniversitaire.cleJour(jour), e.key, s.seance.id)]));
        }
      }
    }
    seances.sort((a, b) => a.prevue.debut.compareTo(b.prevue.debut));

    int de(bool Function(Fiche) garder) {
      final l = declarees.values.where(garder);
      // Une durée corrigée par la scolarité remplace celle du planning.
      bool corrigee(Fiche h) =>
          h.entier('minutes') !=
          (h.date('fin')?.difference(h.date('debut')!).inMinutes ?? -1);
      return minutes([
            for (final h in l)
              if (!corrigee(h)) (h.date('debut')!, h.date('fin')!),
          ]) +
          l.where(corrigee).fold(0, (n, h) => n + h.entier('minutes'));
    }

    bool cours(Fiche h) => h.texte('nature') != 'vacation';
    return BilanHeures(
      planifiees:
          minutes([for (final s in seances) (s.prevue.debut, s.prevue.fin)]),
      assurees: de((h) => cours(h) && h.texte('statut') == 'assuree'),
      annulees: de((h) => cours(h) && h.texte('statut') == 'annulee'),
      nonDeclarees: minutes([
        for (final s in seances)
          if (s.declaration == null && s.prevue.fin.isBefore(maintenant))
            (s.prevue.debut, s.prevue.fin),
      ]),
      vacations: de((h) => !cours(h) && h.texte('statut') == 'assuree'),
      surveillances: minutes([
        for (final e in examens)
          if (!e.oui('annule') &&
              e.texte('surveillantId') == uid &&
              e.date('debut') != null &&
              !e.date('debut')!.isBefore(du) &&
              e.date('debut')!.isBefore(au))
            (e.date('debut')!, e.date('fin')!),
      ]),
      aValider: declarees.values.where((h) => !h.oui('valide')).length,
      contrat: obligation?.entierOuNul('heures'),
      periodeContrat: obligation?.texte('periode') ?? 'annee',
      statut: switch (obligation?.texte('statut')) {
        'permanent' => 'permanent',
        'vacataire' => 'vacataire',
        _ => '',
      },
      seances: seances,
    );
  }
}
