import 'dart:convert';

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/devoir_model.dart';
import '../models/edt_model.dart';
import '../models/promo.dart';
import '../models/seance.dart';

/// Export calendrier au format iCalendar (RFC 5545).
///
/// Les séances sont des heures murales de l'établissement : elles sont écrites
/// dans son fuseau, avec la définition complète du fuseau. Les échéances sont
/// des instants : elles sont écrites en UTC. Un étudiant dont le téléphone est
/// réglé sur un autre pays voit ainsi la bonne heure dans les deux cas.
abstract final class IcsService {
  /// Fuseau de l'établissement, modifiable à la compilation.
  static const fuseauDefaut = String.fromEnvironment('FUSEAU_ETABLISSEMENT',
      defaultValue: 'Africa/Algiers');

  static bool _donnees = false;
  static tz.Location _lieu(String nom) {
    if (!_donnees) {
      tzdata.initializeTimeZones();
      _donnees = true;
    }
    return tz.getLocation(nom);
  }

  /// [semaine] se répète chaque semaine jusqu'à la fin du semestre en cours.
  /// [versions] donne la version de l'emploi du temps, pour que l'agenda
  /// remplace un événement déjà importé au lieu de le dupliquer.
  static String generer({
    required DateTime maintenant,
    Map<String, EdtModel> edts = const {},
    Set<String>? matieres,
    List<DevoirModel> devoirs = const [],
    Map<String, String> nomsMatieres = const {},
    String fuseau = fuseauDefaut,
  }) {
    final lieu = _lieu(fuseau);
    final fin = finSemestre(maintenant);
    final evenements = <String>[];
    final maj = _utc(maintenant);
    final lundi = SemaineType.lundiDe(maintenant);
    for (final edt in edts.values) {
      final semaine = SemaineType.depuisCreneaux(edt.creneaux);
      for (final MapEntry(key: jour, value: seances) in semaine.entries) {
        for (final s in seances) {
          if (matieres != null && !matieres.contains(s.matiereId)) continue;
          // Première occurrence : cette semaine, même passée, pour que
          // l'événement ne change pas selon le jour de l'export.
          final date = DateTime(lundi.year, lundi.month, lundi.day + jour);
          if (date.isAfter(fin)) continue;
          evenements.add(_bloc('VEVENT', [
            'UID:${uidSeance(edt.id, jour, s)}',
            'DTSTAMP:$maj',
            'SEQUENCE:${edt.version}',
            'DTSTART;TZID=$fuseau:${_mural(date, s.heure)}',
            'DTEND;TZID=$fuseau:${_mural(date, s.fin)}',
            'RRULE:FREQ=WEEKLY;UNTIL=${_utc(tz.TZDateTime(lieu, fin.year, fin.month, fin.day, 23, 59, 59))}',
            'SUMMARY:${_texte('${s.matiere} (${s.type})')}',
            if (s.salle.isNotEmpty) 'LOCATION:${_texte(s.salle)}',
            'CATEGORIES:${_texte(s.type)}',
          ]));
        }
      }
    }
    for (final d in devoirs) {
      evenements.add(_bloc('VEVENT', [
        'UID:devoir-${d.id}@unitrack',
        'DTSTAMP:$maj',
        // Une échéance n'a pas de durée.
        'DTSTART:${_utc(d.deadline)}',
        'DTEND:${_utc(d.deadline)}',
        'SUMMARY:${_texte([
          d.titre,
          if (nomsMatieres[d.matiereId] != null) nomsMatieres[d.matiereId],
        ].join(' · '))}',
        'DESCRIPTION:${_texte(d.consigne)}',
        'TRANSP:TRANSPARENT',
      ]));
    }
    return _bloc('VCALENDAR', [
      'VERSION:2.0',
      'PRODID:-//UniTrack//Agenda//FR',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'X-WR-CALNAME:UniTrack',
      if (edts.isNotEmpty) _fuseau(lieu, lundi, fin),
      ...evenements,
    ]);
  }

  /// Fin janvier pour S1, fin juin pour S2. Les dates exactes de l'année ne sont
  /// pas connues de l'application.
  static DateTime finSemestre(DateTime d) => Semestre.enCours(d) == 'S1'
      ? DateTime(d.month >= 9 ? d.year + 1 : d.year, 1, 31)
      : DateTime(d.year, d.month > 6 ? 8 : 6, d.month > 6 ? 31 : 30);

  /// Stable d'un export à l'autre : elle dépend de la place de la séance, pas
  /// de la date ni de la salle.
  static String uidSeance(String edtId, int jour, Seance s) {
    final cle = s.matiereId.isNotEmpty
        ? s.matiereId
        : base64Url.encode(utf8.encode(s.matiere)).replaceAll('=', '');
    return 'seance-$edtId-$jour-${s.heure.replaceAll(':', '')}-$cle@unitrack';
  }

  static String _utc(DateTime d) {
    final u = d.toUtc();
    return '${u.year.toString().padLeft(4, '0')}${_deux(u.month)}${_deux(u.day)}'
        'T${_deux(u.hour)}${_deux(u.minute)}${_deux(u.second)}Z';
  }

  static String _mural(DateTime jour, String heure) {
    final hm = heure.split(':').map((v) => int.tryParse(v) ?? 0).toList();
    return '${jour.year.toString().padLeft(4, '0')}${_deux(jour.month)}${_deux(jour.day)}'
        'T${_deux(hm[0])}${_deux(hm.length > 1 ? hm[1] : 0)}00';
  }

  static String _deux(int n) => n.toString().padLeft(2, '0');

  static String _texte(String s) => s
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll(RegExp(r'\r\n|\r|\n'), '\\n');

  /// Définition du fuseau sur la période, avec ses changements d'heure.
  static String _fuseau(tz.Location lieu, DateTime debut, DateTime fin) {
    String decalage(Duration d) {
      final m = d.inMinutes.abs();
      return '${d.isNegative ? '-' : '+'}${_deux(m ~/ 60)}${_deux(m % 60)}';
    }

    final depart = tz.TZDateTime(lieu, debut.year, debut.month, debut.day);
    final arrivee = tz.TZDateTime(lieu, fin.year, fin.month, fin.day, 23, 59);
    tz.TimeZone zone(int ms) => lieu.timeZone(ms);
    final premiere = zone(depart.millisecondsSinceEpoch);
    String regle(tz.TimeZone avant, tz.TimeZone apres, DateTime local) =>
        _bloc(apres.isDst ? 'DAYLIGHT' : 'STANDARD', [
          'DTSTART:${_mural(local, '${local.hour}:${local.minute}')}',
          'TZOFFSETFROM:${decalage(avant.offset)}',
          'TZOFFSETTO:${decalage(apres.offset)}',
          'TZNAME:${apres.abbreviation}',
        ]);
    var courante = premiere;
    return _bloc('VTIMEZONE', [
      'TZID:${lieu.name}',
      regle(premiere, premiere, DateTime(debut.year, debut.month, debut.day)),
      for (final ms in lieu.transitionAt)
        if (ms > depart.millisecondsSinceEpoch &&
            ms <= arrivee.millisecondsSinceEpoch)
          () {
            final avant = courante;
            courante = zone(ms);
            // L'heure locale du changement s'exprime dans l'ancien décalage.
            final local = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)
                .add(avant.offset);
            return regle(avant, courante, local);
          }(),
    ]);
  }

  static String _bloc(String nom, List<String> lignes) => [
        'BEGIN:$nom',
        for (final l in lignes)
          l.startsWith('BEGIN:') ? l.trimRight() : _plier(l),
        'END:$nom',
        if (nom == 'VCALENDAR') '',
      ].join('\r\n');

  /// Une ligne ne dépasse pas 75 octets, sans couper un caractère.
  static String _plier(String ligne) {
    final sortie = StringBuffer();
    var octets = 0;
    for (final rune in ligne.runes) {
      final c = String.fromCharCode(rune);
      final n = utf8.encode(c).length;
      if (octets + n > 75) {
        sortie.write('\r\n ');
        octets = 1;
      }
      sortie.write(c);
      octets += n;
    }
    return sortie.toString();
  }
}
