import 'package:timezone/timezone.dart' as tz;

import '../l10n/langue.dart';

/// Horloge de l'établissement ouvert, `null` si aucun ne l'est. Réglée par
/// `fuseauProvider` : une échéance se lit à la même heure sur tous les
/// téléphones, même en voyage.
tz.Location? fuseauAffiche;

/// Un instant, à l'horloge de l'établissement. Une date déjà placée dans un
/// fuseau garde le sien.
DateTime aLHeureLocale(DateTime instant) => switch (fuseauAffiche) {
      final f? when instant is! tz.TZDateTime => tz.TZDateTime.from(instant, f),
      _ => instant,
    };

List<String> get _mois => switch (Langue.courante) {
      'ar' => const [
          'جانفي', 'فيفري', 'مارس', 'أفريل', 'ماي', 'جوان', //
          'جويلية', 'أوت', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
        ],
      'en' => const [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
        ],
      _ => const [
          'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', //
          'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
        ],
    };

List<String> get _joursCourts => switch (Langue.courante) {
      'ar' => _joursAr,
      'en' => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
      _ => const ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'],
    };

const _joursAr = [
  'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', //
  'الجمعة', 'السبت', 'الأحد',
];

/// [jour] : 0 pour lundi.
String nomJour(int jour) => switch (Langue.courante) {
      'ar' => _joursAr[jour],
      'en' => const [
          'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
          'Friday', 'Saturday', 'Sunday',
        ][jour],
      _ => const [
          'Lundi', 'Mardi', 'Mercredi', 'Jeudi', //
          'Vendredi', 'Samedi', 'Dimanche',
        ][jour],
    };

/// En arabe, le nom complet : il est court et n'a pas d'abréviation usuelle.
String nomJourCourt(int jour) => _joursCourts[jour];

String heure(DateTime instant) {
  final d = aLHeureLocale(instant);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String jourMois(DateTime d) => '${d.day} ${_mois[d.month - 1]}';

String moisAnnee(DateTime d) => '${_mois[d.month - 1]} ${d.year}';

/// Date d'un calendrier, sans heure : aucun fuseau ne la déplace.
String dateCourte(DateTime d) => '${jourMois(d)} ${d.year}';

/// Jour où un instant a eu lieu, à l'horloge de l'établissement.
String jourInstant(DateTime d) => dateCourte(aLHeureLocale(d));

/// « Lundi 5 janv. »
String dateLongue(DateTime d) => '${nomJour(d.weekday - 1)} ${jourMois(d)}';

String dateHeure(DateTime d) =>
    t('{date} à {heure}', {'date': jourInstant(d), 'heure': heure(d)});

/// « Lun 5 janv. 08:30 »
String seanceDatee(DateTime instant) {
  final d = aLHeureLocale(instant);
  return '${_joursCourts[d.weekday - 1]} ${jourMois(d)} ${heure(d)}';
}

int joursEntre(DateTime de, DateTime a) => DateTime.utc(a.year, a.month, a.day)
    .difference(DateTime.utc(de.year, de.month, de.day))
    .inDays;

/// « 10:42 », « Hier », « Lun » ou la date.
String dateMessage(DateTime instant, [DateTime? reference]) {
  final d = aLHeureLocale(instant);
  final jours = joursEntre(d, aLHeureLocale(reference ?? DateTime.now()));
  if (jours <= 0) return heure(d);
  if (jours == 1) return t('Hier');
  if (jours < 7) return _joursCourts[d.weekday - 1];
  return dateCourte(d);
}

String ilYA(DateTime d, [DateTime? reference]) {
  final ecart = (reference ?? DateTime.now()).difference(d);
  if (ecart.inMinutes < 1) return t('À l\'instant');
  if (ecart.inMinutes < 60) return t('Il y a {n} min', {'n': ecart.inMinutes});
  if (ecart.inHours < 24) return t('Il y a {n} h', {'n': ecart.inHours});
  return t('Il y a {n} j', {'n': ecart.inDays});
}

/// Échéance ou séance à venir : « dans 45 min », « demain à 08:30 »,
/// « Jeu 7 janv. à 08:30 ».
String dansCombien(DateTime instant, [DateTime? reference]) {
  final d = aLHeureLocale(instant);
  final maintenant = aLHeureLocale(reference ?? DateTime.now());
  final ecart = d.difference(maintenant);
  if (ecart.isNegative) return ilYA(d, maintenant);
  if (ecart.inMinutes < 60) {
    return t('dans {n} min', {'n': ecart.inMinutes + 1});
  }
  final jours = joursEntre(maintenant, d);
  if (jours == 0) return t('aujourd\'hui à {heure}', {'heure': heure(d)});
  if (jours == 1) return t('demain à {heure}', {'heure': heure(d)});
  return t('{date} à {heure}', {
    'date': '${_joursCourts[d.weekday - 1]} ${jourMois(d)}',
    'heure': heure(d),
  });
}
