const _mois = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', //
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
];
const _joursCourts = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

String heure(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String dateCourte(DateTime d) => '${d.day} ${_mois[d.month - 1]} ${d.year}';

String dateHeure(DateTime d) => '${dateCourte(d)} à ${heure(d)}';

/// « Lun 5 janv. 08:30 »
String seanceDatee(DateTime d) =>
    '${_joursCourts[d.weekday - 1]} ${d.day} ${_mois[d.month - 1]} ${heure(d)}';

int _joursEcoules(DateTime d, DateTime maintenant) =>
    DateTime.utc(maintenant.year, maintenant.month, maintenant.day)
        .difference(DateTime.utc(d.year, d.month, d.day))
        .inDays;

/// « 10:42 », « Hier », « Lun » ou la date.
String dateMessage(DateTime d, [DateTime? reference]) {
  final jours = _joursEcoules(d, reference ?? DateTime.now());
  if (jours <= 0) return heure(d);
  if (jours == 1) return 'Hier';
  if (jours < 7) return _joursCourts[d.weekday - 1];
  return dateCourte(d);
}

String ilYA(DateTime d, [DateTime? reference]) {
  final ecart = (reference ?? DateTime.now()).difference(d);
  if (ecart.inMinutes < 1) return "À l'instant";
  if (ecart.inMinutes < 60) return 'Il y a ${ecart.inMinutes} min';
  if (ecart.inHours < 24) return 'Il y a ${ecart.inHours} h';
  return 'Il y a ${ecart.inDays} j';
}
