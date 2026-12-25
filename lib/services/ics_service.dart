import 'dart:convert';

import 'package:timezone/timezone.dart' as tz;

import '../models/calendrier_model.dart';
import '../models/devoir_model.dart';
import '../models/edt_model.dart';
import '../models/seance.dart';

/// Export calendrier au format iCalendar (RFC 5545).
///
/// Les séances sont des heures murales de l'établissement : elles sont écrites
/// dans son fuseau, avec la définition complète du fuseau. Les échéances sont
/// des instants : elles sont écrites en UTC. Un étudiant dont le téléphone est
/// réglé sur un autre pays voit ainsi la bonne heure dans les deux cas.
abstract final class IcsService {
  /// [semaine] se répète chaque semaine jusqu'à la fin du semestre en cours.
  /// [versions] donne la version de l'emploi du temps, pour que l'agenda
  /// remplace un événement déjà importé au lieu de le dupliquer.
  static String generer({
    required DateTime maintenant,
    Map<String, EdtModel> edts = const {},
    Set<String>? matieres,
    List<DevoirModel> devoirs = const [],
    Map<String, String> nomsMatieres = const {},
    CalendrierUniversitaire calendrier = const CalendrierUniversitaire(),
    String etablissement = '',
  }) {
    final lieu = calendrier.lieu;
    final fuseau = calendrier.fuseau;
    final ici = calendrier.aHeureLocale(maintenant);
    final fin = calendrier.finSemestre(ici);
    // Deux établissements peuvent avoir les mêmes codes de promotion.
    final prefixe = etablissement.isEmpty ? '' : '$etablissement-';
    final evenements = <String>[];
    final maj = _utc(maintenant);
    final lundi = SemaineType.lundiDe(ici);
    for (final edt in edts.values) {
      final semaine = SemaineType.depuisCreneaux(edt.creneaux);
      for (final MapEntry(key: jour, value: seances) in semaine.entries) {
        for (final s in seances) {
          if (matieres != null && !matieres.contains(s.matiereId)) continue;
          // Première occurrence : cette semaine, même passée, pour que
          // l'événement ne change pas selon le jour de l'export.
          final date = s.exceptionnelle
              ? DateTime.parse(s.date)
              : DateTime(lundi.year, lundi.month, lundi.day + jour);
          if (date.isAfter(fin) || date.isBefore(lundi)) continue;
          evenements.add(_bloc('VEVENT', [
            'UID:seance-$prefixe${edt.id}-${_cle(s.id)}@unitrack',
            'DTSTAMP:$maj',
            'SEQUENCE:${edt.version}',
            'DTSTART;TZID=$fuseau:${_mural(date, s.heure)}',
            'DTEND;TZID=$fuseau:${_mural(date, s.fin)}',
            if (!s.exceptionnelle) ...[
              'RRULE:FREQ=WEEKLY;UNTIL=${_utc(tz.TZDateTime(lieu, fin.year, fin.month, fin.day, 23, 59, 59))}',
              // Jour férié ou période d'examens : l'occurrence est retirée de
              // la répétition, avec la même règle que l'accueil.
              for (var j = date;
                  !j.isAfter(fin);
                  j = DateTime(j.year, j.month, j.day + 7))
                if (!s.aLieu(j, calendrier))
                  'EXDATE;TZID=$fuseau:${_mural(j, s.heure)}',
            ],
            'SUMMARY:${_texte('${s.matiere} (${s.type})')}',
            if (s.salle.isNotEmpty) 'LOCATION:${_texte(s.salle)}',
            'CATEGORIES:${_texte(s.type)}',
          ]));
        }
      }
    }
    for (final d in devoirs) {
      evenements.add(_bloc('VEVENT', [
        'UID:devoir-$prefixe${d.id}@unitrack',
        'DTSTAMP:$maj',
        // Un instant : sans DTEND, qui doit suivre strictement DTSTART.
        'DTSTART:${_utc(d.deadline)}',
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

  /// Rendez-vous déjà datés, écrits en UTC : l'agenda privé d'un enseignant,
  /// qui réunit plusieurs établissements et plusieurs fuseaux.
  static String rendezVous(
          DateTime maintenant,
          Iterable<({String id, String titre, DateTime debut, DateTime fin})>
              liste) =>
      _bloc('VCALENDAR', [
        'VERSION:2.0',
        'PRODID:-//UniTrack//Agenda//FR',
        'CALSCALE:GREGORIAN',
        'METHOD:PUBLISH',
        'X-WR-CALNAME:UniTrack',
        for (final r in liste)
          _bloc('VEVENT', [
            'UID:${_cle(r.id)}@unitrack',
            'DTSTAMP:${_utc(maintenant)}',
            'DTSTART:${_utc(r.debut)}',
            'DTEND:${_utc(r.fin)}',
            'SUMMARY:${_texte(r.titre)}',
          ]),
      ]);

  /// Un identifiant de calendrier reste en ASCII.
  static String _cle(String id) => RegExp(r'^[\w.-]+$').hasMatch(id)
      ? id
      : base64Url.encode(utf8.encode(id)).replaceAll('=', '');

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
