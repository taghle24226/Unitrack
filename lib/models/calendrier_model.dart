import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'parse.dart';

/// Période d'un semestre, en « MM-JJ ». Une fin avant le début passe l'année.
class PeriodeSemestre {
  final String code, debut, fin;
  const PeriodeSemestre(this.code, this.debut, this.fin);

  Map<String, dynamic> toMap() => {'code': code, 'debut': debut, 'fin': fin};
}

/// Période sans cours ordinaires, par exemple une session d'examens. Les
/// séances programmées à une date précise et les examens ont toujours lieu.
class Suspension {
  /// Premier et dernier jour compris, en « 2027-01-18 ».
  final String du, au, nom;
  const Suspension(this.du, this.au, this.nom);

  bool contient(String jour) =>
      jour.compareTo(du) >= 0 && jour.compareTo(au) <= 0;

  Map<String, dynamic> toMap() => {'du': du, 'au': au, 'nom': nom};
}

/// Calendrier d'un établissement. Tout est réglable par sa direction : fuseau,
/// jours ouvrés, dates des semestres et jours fériés.
class CalendrierUniversitaire {
  final String fuseau;

  /// 0 pour lundi, 6 pour dimanche.
  final Set<int> joursOuvres;

  /// Premier jour de l'année universitaire, en « MM-JJ ».
  final String debutAnnee;
  final List<PeriodeSemestre> semestres;

  /// « 2026-11-28 » → nom du jour férié.
  final Map<String, String> feries;
  final List<Suspension> suspensions;

  /// Minutes pour passer d'un campus à un autre. 0 : non renseigné.
  final int trajetMinutes;

  const CalendrierUniversitaire({
    this.fuseau = 'Africa/Nouakchott',
    this.joursOuvres = const {0, 1, 2, 3, 4},
    this.debutAnnee = '09-01',
    this.semestres = const [
      PeriodeSemestre('S1', '09-01', '01-31'),
      PeriodeSemestre('S2', '02-01', '06-30'),
    ],
    this.feries = const {},
    this.suspensions = const [],
    this.trajetMinutes = 0,
  });

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final _moisJour = RegExp(r'^(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$');

  /// Une valeur absente ou invalide laisse le réglage par défaut.
  factory CalendrierUniversitaire.fromMap(Map<String, dynamic> m) {
    const base = CalendrierUniversitaire();
    String mj(Object? v, String repli) =>
        v is String && _moisJour.hasMatch(v) ? v : repli;
    final jours = {
      if (m['joursOuvres'] case final List l)
        for (final j in l.map(lireInt))
          if (j != null && j >= 0 && j <= 6) j,
    };
    final semestres = [
      for (final s in lireMaps(m['semestres']))
        if ('${s['code'] ?? ''}'.isNotEmpty &&
            _moisJour.hasMatch('${s['debut']}') &&
            _moisJour.hasMatch('${s['fin']}'))
          PeriodeSemestre('${s['code']}', '${s['debut']}', '${s['fin']}'),
    ];
    return CalendrierUniversitaire(
      fuseau: fuseauConnu('${m['fuseau']}') ? '${m['fuseau']}' : base.fuseau,
      joursOuvres: jours.isEmpty ? base.joursOuvres : jours,
      debutAnnee: mj(m['debutAnnee'], base.debutAnnee),
      semestres: semestres.isEmpty ? base.semestres : semestres,
      feries: {
        for (final f in lireMaps(m['feries']))
          if (_date.hasMatch('${f['date']}'))
            '${f['date']}': '${f['nom'] ?? ''}',
      },
      suspensions: [
        for (final s in lireMaps(m['suspensions']))
          if (_date.hasMatch('${s['du']}') && _date.hasMatch('${s['au']}'))
            Suspension('${s['du']}', '${s['au']}', '${s['nom'] ?? ''}'),
      ],
      trajetMinutes: (lireInt(m['trajetMinutes']) ?? 0).clamp(0, 240),
    );
  }

  Map<String, dynamic> toMap() => {
        'fuseau': fuseau,
        'joursOuvres': joursOuvres.toList()..sort(),
        'debutAnnee': debutAnnee,
        'semestres': [for (final s in semestres) s.toMap()],
        'feries': [
          for (final e in feries.entries) {'date': e.key, 'nom': e.value},
        ],
        'suspensions': [for (final s in suspensions) s.toMap()],
        'trajetMinutes': trajetMinutes,
      };

  static bool _donnees = false;
  static void _charger() {
    if (_donnees) return;
    tzdata.initializeTimeZones();
    _donnees = true;
  }

  static bool fuseauConnu(String nom) {
    _charger();
    return tz.timeZoneDatabase.locations.containsKey(nom);
  }

  tz.Location get lieu {
    _charger();
    return tz.getLocation(fuseau);
  }

  /// Heure lue sur l'horloge de l'établissement, quel que soit le réglage du
  /// téléphone. L'instant ne change pas.
  tz.TZDateTime aHeureLocale(DateTime instant) =>
      tz.TZDateTime.from(instant, lieu);

  /// Début d'un jour de l'établissement, [decalage] jours après [instant].
  tz.TZDateTime jour(DateTime instant, [int decalage = 0]) {
    final d = aHeureLocale(instant);
    return tz.TZDateTime(lieu, d.year, d.month, d.day + decalage);
  }

  static String cleJour(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_mj(d)}';

  static String _mj(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String? ferie(DateTime jour) => feries[cleJour(jour)];

  /// Pourquoi les cours hebdomadaires n'ont pas lieu ce jour-là, `null` s'ils
  /// ont lieu. Règle unique de l'accueil, de la journée, des appels et de
  /// l'export.
  String? fermeture(DateTime jour) {
    final cle = cleJour(jour);
    return feries[cle] ??
        suspensions.where((s) => s.contient(cle)).firstOrNull?.nom;
  }

  /// Le jour est-il dans un semestre ? En dehors, la semaine type ne s'applique
  /// pas au compte des heures.
  bool enSemestre(DateTime jour) {
    final j = _mj(jour);
    return semestres.any((s) => s.debut.compareTo(s.fin) <= 0
        ? j.compareTo(s.debut) >= 0 && j.compareTo(s.fin) <= 0
        : j.compareTo(s.debut) >= 0 || j.compareTo(s.fin) <= 0);
  }

  /// Jour affiché par défaut : aujourd'hui, ou le prochain jour ouvré.
  int jourCourant(DateTime date) {
    for (var i = 0; i < 7; i++) {
      final j = (date.weekday - 1 + i) % 7;
      if (joursOuvres.contains(j)) return j;
    }
    return 0;
  }

  /// « 2026-2027 » : l'année qui a commencé le dernier [debutAnnee].
  String anneeUniversitaire(DateTime date) {
    final debut =
        _mj(date).compareTo(debutAnnee) >= 0 ? date.year : date.year - 1;
    return '$debut-${debut + 1}';
  }

  /// Semestre en cours, ou le prochain pendant les vacances. Sert seulement à
  /// choisir ce qui s'affiche en premier.
  PeriodeSemestre semestre(DateTime date) {
    final jour = _mj(date);
    bool dans(PeriodeSemestre s) => s.debut.compareTo(s.fin) <= 0
        ? jour.compareTo(s.debut) >= 0 && jour.compareTo(s.fin) <= 0
        : jour.compareTo(s.debut) >= 0 || jour.compareTo(s.fin) <= 0;
    for (final s in semestres) {
      if (dans(s)) return s;
    }
    // Vacances : on garde le dernier semestre fini tant que la nouvelle année
    // n'a pas commencé, pour laisser ses notes à l'écran.
    PeriodeSemestre? dernier;
    var ecart = 1 << 30;
    for (final s in semestres) {
      final f = s.fin.split('-').map(int.parse).toList();
      var fin = DateTime.utc(date.year, f[0], f[1]);
      final j = DateTime.utc(date.year, date.month, date.day);
      if (fin.isAfter(j)) fin = DateTime.utc(date.year - 1, f[0], f[1]);
      final e = j.difference(fin).inDays;
      if (e < ecart) (ecart, dernier) = (e, s);
    }
    return dernier ?? semestres.first;
  }

  /// Dernier jour des cours. Pendant les vacances, la fin de l'année en cours.
  DateTime finSemestre(DateTime date) {
    final s = semestre(date);
    final f = s.fin.split('-').map(int.parse).toList();
    final fin = DateTime(date.year, f[0], f[1]);
    final jour = DateTime(date.year, date.month, date.day);
    if (!fin.isBefore(jour)) return fin;
    if (s.debut.compareTo(s.fin) > 0 && _mj(date).compareTo(s.debut) >= 0) {
      return DateTime(date.year + 1, f[0], f[1]);
    }
    final d = debutAnnee.split('-').map(int.parse).toList();
    var debut = DateTime(date.year, d[0], d[1]);
    if (!debut.isAfter(jour)) debut = DateTime(date.year + 1, d[0], d[1]);
    return DateTime(debut.year, debut.month, debut.day - 1);
  }
}
