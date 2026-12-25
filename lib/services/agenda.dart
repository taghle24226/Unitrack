import 'package:timezone/timezone.dart' as tz;

import '../models/calendrier_model.dart';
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
    final h = int.tryParse(hm[0]) ?? 0;
    final m = hm.length > 1 ? int.tryParse(hm[1]) ?? 0 : 0;
    // À l'heure de l'établissement quand [jour] y est exprimé.
    return jour is tz.TZDateTime
        ? tz.TZDateTime(jour.location, jour.year, jour.month, jour.day, h, m)
        : DateTime(jour.year, jour.month, jour.day, h, m);
  }

  /// Séances tenues ce [jour]. Le [calendrier] est exigé : sans lui, un cours
  /// réapparaîtrait un jour férié.
  static List<SeancePrevue> seances(
          Semaine semaine, DateTime jour, CalendrierUniversitaire calendrier) =>
      [
        for (final s in semaine[jour.weekday - 1] ?? const <Seance>[])
          if (s.aLieu(jour, calendrier))
            SeancePrevue(s, _a(jour, s.heure), _a(jour, s.fin)),
      ];

  /// Séance en cours, ou la suivante dans les quatre semaines : une semaine
  /// peut être fériée ou réservée aux examens.
  static SeancePrevue? prochaine(Semaine semaine, DateTime maintenant,
      CalendrierUniversitaire calendrier) {
    for (var j = 0; j <= 28; j++) {
      final jour = calendrier.jour(maintenant, j);
      for (final s in seances(semaine, jour, calendrier)) {
        if (s.fin.isAfter(maintenant)) return s;
      }
    }
    return null;
  }

  /// Devoirs qui attendent encore un rendu, le plus urgent d'abord. Un devoir
  /// en retard reste visible une semaine, un travail retourné par l'enseignant
  /// jusqu'à sa nouvelle version.
  static List<DevoirModel> aRendre(Iterable<DevoirModel> devoirs,
      Iterable<RenduModel> rendus, DateTime maintenant) {
    final parDevoir = {for (final r in rendus) r.devoirId: r};
    final limite = maintenant.subtract(const Duration(days: 7));
    return [
      for (final d in devoirs)
        if (etatTravail(parDevoir[d.id], d.deadline, maintenant) case final etat
            when !etat.fait &&
                (etat == EtatTravail.aReprendre || d.deadline.isAfter(limite)))
          d,
    ]..sort((a, b) => a.deadline.compareTo(b.deadline));
  }

  /// Échéances qui tombent ce [jour] à l'horloge de l'établissement : une
  /// échéance est un instant, le téléphone peut déjà être au lendemain.
  static List<DevoirModel> echeances(Iterable<DevoirModel> devoirs,
          DateTime jour, CalendrierUniversitaire calendrier) =>
      [
        for (final d in devoirs)
          if (CalendrierUniversitaire.cleJour(
                  calendrier.aHeureLocale(d.deadline)) ==
              CalendrierUniversitaire.cleJour(jour))
            d,
      ]..sort((a, b) => a.deadline.compareTo(b.deadline));
}
