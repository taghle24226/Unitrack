import '../models/calendrier_model.dart';
import '../models/fiche.dart';
import '../models/matiere_model.dart';
import '../models/seance.dart';
import 'agenda.dart';

enum TypeConflit { salle, enseignant, promotion }

typedef Occupation = ({String promoId, int jour, Seance seance});

class ConflitEdt {
  final TypeConflit type;
  final Occupation a, b;

  /// Salle ou enseignant demandé deux fois, ou promotion.
  final String ressource;

  const ConflitEdt(this.type, this.a, this.b, this.ressource);

  bool concerne(String promoId) => a.promoId == promoId || b.promoId == promoId;
}

/// Compare les semaines types de toutes les promotions.
///
/// Deux séances qui se touchent (l'une finit quand l'autre commence) ne sont
/// pas en conflit. Un cours commun à deux promotions est signalé : l'agent
/// sait s'il est voulu, l'application non.
List<ConflitEdt> detecterConflits(
  Map<String, Semaine> semaines,
  Iterable<MatiereModel> matieres, [
  CalendrierUniversitaire? calendrier,
]) {
  final profs = {
    for (final m in matieres)
      if (m.enseignantId.isNotEmpty) m.id: (m.enseignantId, m.enseignantNom),
  };
  String salle(Seance s) =>
      s.salle.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final conflits = <ConflitEdt>[];
  for (var jour = 0; jour < 7; jour++) {
    final du = <Occupation>[
      for (final e in semaines.entries)
        for (final s in e.value[jour] ?? const <Seance>[])
          (promoId: e.key, jour: jour, seance: s),
    ]..sort((x, y) => x.seance.heure.compareTo(y.seance.heure));
    for (var i = 0; i < du.length; i++) {
      for (var k = i + 1; k < du.length; k++) {
        final a = du[i], b = du[k];
        // Triées par heure : les suivantes commencent encore plus tard.
        if (b.seance.heure.compareTo(a.seance.fin) >= 0) break;
        if (!a.seance.chevauche(b.seance, calendrier)) continue;
        if (salle(a.seance).isNotEmpty && salle(a.seance) == salle(b.seance)) {
          conflits
              .add(ConflitEdt(TypeConflit.salle, a, b, a.seance.salle.trim()));
        }
        final prof = profs[a.seance.matiereId];
        if (prof != null && prof.$1 == profs[b.seance.matiereId]?.$1) {
          conflits.add(ConflitEdt(TypeConflit.enseignant, a, b, prof.$2));
        }
        if (a.promoId == b.promoId && a.seance.memesEtudiants(b.seance)) {
          conflits.add(ConflitEdt(TypeConflit.promotion, a, b, a.promoId));
        }
      }
    }
  }
  return conflits;
}

/// Examens à venir que gêne la [semaine] de [promoId] : mêmes étudiants ou même
/// salle. Un cours suspendu ce jour-là ne gêne pas.
List<Fiche> examensGenes(String promoId, Semaine semaine,
    Iterable<Fiche> examens, CalendrierUniversitaire c, DateTime maintenant) {
  String net(String s) => s.trim().toLowerCase();
  return [
    for (final e in examens)
      if (!e.oui('annule') &&
          (e.date('debut')?.isAfter(maintenant) ?? false) &&
          Agenda.seances(semaine, c.jour(e.date('debut')!), c).any((s) =>
              s.debut.isBefore(e.date('fin')!) &&
              s.fin.isAfter(e.date('debut')!) &&
              ((e.texte('promoId') == promoId &&
                      (s.seance.groupe.isEmpty ||
                          e.texte('groupe').isEmpty ||
                          net(s.seance.groupe) == net(e.texte('groupe')))) ||
                  (e.texte('salle').isNotEmpty &&
                      net(s.seance.salle) == net(e.texte('salle'))))))
        e,
  ];
}
