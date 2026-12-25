import 'package:timezone/timezone.dart' as tz;

import 'calendrier_model.dart';
import 'edt_model.dart';
import 'parse.dart';

/// Une séance de l'emploi du temps : hebdomadaire, ou exceptionnelle si elle
/// porte une [date].
class Seance {
  final String heure;
  final String fin;
  final String matiere;
  final String salle;
  final String type;
  final int colorIdx;

  /// Vide pour une séance saisie librement (conférence, examen blanc…).
  final String matiereId;

  /// Donné à la création et gardé quand la séance change d'heure ou de jour :
  /// un agenda déjà importé la déplace au lieu de la dupliquer.
  final String id;

  /// « 2026-12-26 » pour une séance programmée ce seul jour, même férié. Vide
  /// pour une séance de chaque semaine.
  final String date;

  /// Vide : toute la promotion.
  final String groupe;

  const Seance({
    required this.heure,
    required this.fin,
    required this.matiere,
    required this.salle,
    required this.type,
    required this.colorIdx,
    this.matiereId = '',
    this.id = '',
    this.date = '',
    this.groupe = '',
  });

  factory Seance.fromMap(Map<String, dynamic> map) => Seance(
        heure: map['heure']?.toString() ?? '',
        fin: map['fin']?.toString() ?? '',
        matiere: map['matiere']?.toString() ?? '',
        salle: map['salle']?.toString() ?? '',
        type: map['type']?.toString() ?? 'Cours',
        colorIdx: lireInt(map['colorIdx']) ?? 0,
        matiereId: map['matiereId']?.toString() ?? '',
        // Séance antérieure : sa place d'origine l'identifie, puis cette valeur
        // est enregistrée à la prochaine publication.
        id: map['id']?.toString() ??
            '${map['jour'] ?? 0}-${'${map['heure'] ?? ''}'.replaceAll(':', '')}-'
                '${map['matiereId'] ?? ''}',
        date: map['date']?.toString() ?? '',
        groupe: map['groupe']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'heure': heure,
        'fin': fin,
        'matiere': matiere,
        'salle': salle,
        'type': type,
        'colorIdx': colorIdx,
        'matiereId': matiereId,
        if (id.isNotEmpty) 'id': id,
        if (date.isNotEmpty) 'date': date,
        if (groupe.isNotEmpty) 'groupe': groupe,
      };

  bool get exceptionnelle => date.isNotEmpty;

  /// La séance se tient-elle ce [jour] de la semaine où elle est placée ?
  bool aLieu(DateTime jour, CalendrierUniversitaire? calendrier) =>
      exceptionnelle
          ? date == CalendrierUniversitaire.cleJour(jour)
          : calendrier?.fermeture(jour) == null;

  /// Les mêmes étudiants sont-ils attendus aux deux ? Deux groupes différents
  /// d'une promotion peuvent travailler en même temps.
  bool memesEtudiants(Seance autre) =>
      groupe.isEmpty ||
      autre.groupe.isEmpty ||
      groupe.toLowerCase() == autre.groupe.toLowerCase();

  bool get estTdOuTp => type == 'TD' || type == 'TP';

  /// Deux séances se chevauchent si l'une commence avant la fin de l'autre.
  /// Deux dates différentes ne se gênent pas, ni une séance hebdomadaire le
  /// jour où le [calendrier] la suspend.
  bool chevauche(Seance autre, [CalendrierUniversitaire? calendrier]) =>
      (!exceptionnelle || !autre.exceptionnelle || date == autre.date) &&
      (exceptionnelle == autre.exceptionnelle ||
          calendrier?.fermeture(
                  DateTime.parse(exceptionnelle ? date : autre.date)) ==
              null) &&
      heure.compareTo(autre.fin) < 0 &&
      autre.heure.compareTo(fin) < 0;
}

/// Semaine type : jour (0 = lundi … 6 = dimanche) → séances triées par heure.
typedef Semaine = Map<int, List<Seance>>;

abstract final class SemaineType {
  static Semaine depuisCreneaux(List<Map<String, dynamic>> creneaux) {
    final semaine = {for (var j = 0; j < 7; j++) j: <Seance>[]};
    for (final c in creneaux) {
      final jour = lireInt(c['jour']);
      if (jour == null || !semaine.containsKey(jour)) continue;
      semaine[jour]!.add(Seance.fromMap(c));
    }
    for (final seances in semaine.values) {
      seances.sort((a, b) => a.heure.compareTo(b.heure));
    }
    return semaine;
  }

  static List<Map<String, dynamic>> versCreneaux(Semaine semaine) => [
        for (final e in semaine.entries)
          for (final s in e.value) {'jour': e.key, ...s.toMap()},
      ];

  /// Réunit plusieurs emplois du temps en ne gardant que [matiereIds].
  static Semaine pourMatieres(List<EdtModel> edts, Set<String> matiereIds) =>
      depuisCreneaux([
        for (final edt in edts)
          for (final c in edt.creneaux)
            if (matiereIds.contains(c['matiereId'])) c,
      ]);

  /// Pour l'affichage : une séance exceptionnelle passée n'y figure plus.
  static Semaine aVenir(Semaine semaine, DateTime jour) {
    final cle = CalendrierUniversitaire.cleJour(jour);
    return {
      for (final e in semaine.entries)
        e.key: [
          for (final s in e.value)
            if (!s.exceptionnelle || s.date.compareTo(cle) >= 0) s,
        ],
    };
  }

  static DateTime lundiDe(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday - 1));
}

/// Une séance de la semaine type placée à une date précise.
class SeanceDatee {
  final Seance seance;
  final DateTime date;

  const SeanceDatee(this.seance, this.date);

  /// Séances de TD/TP déjà commencées sur les [semaines] dernières semaines,
  /// de la plus récente à la plus ancienne.
  static List<SeanceDatee> passees(
    Semaine semaine,
    String matiereId,
    DateTime maintenant, {
    int semaines = 4,
    CalendrierUniversitaire? calendrier,
  }) {
    // Les séances sont à l'heure de l'établissement, pas à celle du téléphone.
    final lieu = calendrier?.lieu;
    if (calendrier != null) maintenant = calendrier.aHeureLocale(maintenant);
    final lundi = SemaineType.lundiDe(maintenant);
    final resultat = <SeanceDatee>[];
    for (var s = 0; s < semaines; s++) {
      for (final entree in semaine.entries) {
        for (final seance in entree.value) {
          if (seance.matiereId != matiereId || !seance.estTdOuTp) continue;
          final hm = seance.heure.split(':');
          final jour = lundi.day - 7 * s + entree.key;
          final h = int.tryParse(hm.first) ?? 0;
          final m = hm.length > 1 ? int.tryParse(hm[1]) ?? 0 : 0;
          final date = lieu == null
              ? DateTime(lundi.year, lundi.month, jour, h, m)
              : tz.TZDateTime(lieu, lundi.year, lundi.month, jour, h, m);
          if (!seance.aLieu(date, calendrier)) continue;
          if (!date.isAfter(maintenant)) {
            resultat.add(SeanceDatee(seance, date));
          }
        }
      }
    }
    return resultat..sort((a, b) => b.date.compareTo(a.date));
  }
}
