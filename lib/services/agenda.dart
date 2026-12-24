import '../models/devoir_model.dart';
import '../models/rendu_model.dart';
import '../models/seance.dart';

/// Une séance de la semaine type, placée à une date.
class SeancePrevue {
  final Seance seance;
  final DateTime debut, fin;
  const SeancePrevue(this.seance, this.debut, this.fin);

  bool enCours(DateTime maintenant) =>
      !maintenant.isBefore(debut) && maintenant.isBefore(fin);
}

/// Vue « Aujourd'hui » : elle se déduit de l'emploi du temps et des échéances,
/// rien n'est enregistré.
abstract final class Agenda {
  static DateTime _a(DateTime jour, String heure) {
    final hm = heure.split(':');
    return DateTime(jour.year, jour.month, jour.day, int.tryParse(hm[0]) ?? 0,
        hm.length > 1 ? int.tryParse(hm[1]) ?? 0 : 0);
  }

  static List<SeancePrevue> seances(Semaine semaine, DateTime jour) => [
        for (final s in semaine[jour.weekday - 1] ?? const <Seance>[])
          SeancePrevue(s, _a(jour, s.heure), _a(jour, s.fin)),
      ];

  /// Séance en cours, ou la suivante dans les sept jours.
  static SeancePrevue? prochaine(Semaine semaine, DateTime maintenant) {
    for (var j = 0; j <= 7; j++) {
      final jour =
          DateTime(maintenant.year, maintenant.month, maintenant.day + j);
      for (final s in seances(semaine, jour)) {
        if (s.fin.isAfter(maintenant)) return s;
      }
    }
    return null;
  }

  /// Devoirs qui attendent encore un rendu, le plus urgent d'abord. Un devoir
  /// en retard reste visible une semaine.
  static List<DevoirModel> aRendre(Iterable<DevoirModel> devoirs,
      Iterable<RenduModel> rendus, DateTime maintenant) {
    final faits = {for (final r in rendus) r.devoirId};
    final limite = maintenant.subtract(const Duration(days: 7));
    return [
      for (final d in devoirs)
        if (!faits.contains(d.id) && d.deadline.isAfter(limite)) d,
    ]..sort((a, b) => a.deadline.compareTo(b.deadline));
  }

  static List<DevoirModel> echeances(
          Iterable<DevoirModel> devoirs, DateTime jour) =>
      [
        for (final d in devoirs)
          if (d.deadline.year == jour.year &&
              d.deadline.month == jour.month &&
              d.deadline.day == jour.day)
            d,
      ]..sort((a, b) => a.deadline.compareTo(b.deadline));
}
