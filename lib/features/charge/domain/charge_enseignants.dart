import '../../../models/matiere_model.dart';
import '../../../models/seance.dart';

typedef SeanceChargee = ({String promoId, int jour, Seance seance});

/// Ce qu'un enseignant assure chaque semaine, d'après les plannings publiés.
class ChargeEnseignant {
  final String id, nom;
  final List<MatiereModel> matieres;
  final List<SeanceChargee> seances;
  const ChargeEnseignant(this.id, this.nom, this.matieres, this.seances);

  /// Temps réel : deux promotions réunies au même moment comptent une fois.
  int get minutes {
    var total = 0;
    for (var jour = 0; jour < 7; jour++) {
      var fini = 0;
      for (final s in seances.where((s) => s.jour == jour)) {
        final debut = _minutes(s.seance.heure), fin = _minutes(s.seance.fin);
        if (fin <= fini) continue;
        total += fin - (debut > fini ? debut : fini);
        fini = fin;
      }
    }
    return total;
  }

  int get jours => {for (final s in seances) s.jour}.length;

  Set<String> get promos => {
        for (final m in matieres) m.promoId,
      };

  static int _minutes(String heure) {
    final p = heure.split(':');
    return (int.tryParse(p.first) ?? 0) * 60 +
        (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }
}

/// Charge de chaque enseignant de [noms], du plus occupé au moins occupé. Un
/// enseignant sans séance est gardé : c'est lui qu'on cherche pour affecter une
/// matière.
List<ChargeEnseignant> chargesEnseignants(
  Map<String, Semaine> semaines,
  Iterable<MatiereModel> matieres,
  Map<String, String> noms,
) {
  final parProf = {for (final id in noms.keys) id: <MatiereModel>[]};
  final tousLesNoms = {...noms};
  for (final m in matieres) {
    if (m.enseignantId.isEmpty) continue;
    parProf.putIfAbsent(m.enseignantId, () => []).add(m);
    tousLesNoms.putIfAbsent(m.enseignantId, () => m.enseignantNom);
  }
  return [
    for (final e in parProf.entries)
      ChargeEnseignant(
          e.key,
          tousLesNoms[e.key]!,
          e.value,
          [
            for (final s in semaines.entries)
              for (final j in s.value.entries)
                for (final x in j.value)
                  if (!x.exceptionnelle &&
                      e.value.any((m) => m.id == x.matiereId))
                    (promoId: s.key, jour: j.key, seance: x),
          ]..sort((a, b) => a.jour != b.jour
              ? a.jour.compareTo(b.jour)
              : a.seance.heure.compareTo(b.seance.heure))),
  ]..sort((a, b) => a.minutes != b.minutes
      ? b.minutes.compareTo(a.minutes)
      : a.nom.compareTo(b.nom));
}

/// « 6 h », « 1 h 30 ».
String dureeTexte(int minutes) => minutes % 60 == 0
    ? '${minutes ~/ 60} h'
    : '${minutes ~/ 60} h ${'${minutes % 60}'.padLeft(2, '0')}';
