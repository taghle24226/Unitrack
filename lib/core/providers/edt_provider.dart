import 'package:flutter_riverpod/flutter_riverpod.dart';

// ── Modèle d'une séance ───────────────────────────────────────────────────────
class Seance {
  final String heure;
  final String fin;
  final String matiere;
  final String salle;
  final String type;
  final int colorIdx;

  const Seance({
    required this.heure,
    required this.fin,
    required this.matiere,
    required this.salle,
    required this.type,
    required this.colorIdx,
  });

  Map<String, dynamic> toMap() => {
        'heure': heure,
        'fin': fin,
        'matiere': matiere,
        'salle': salle,
        'type': type,
        'colorIdx': colorIdx,
      };
}

// ── État partagé de l'emploi du temps ────────────────────────────────────────
class EdtNotifier extends Notifier<Map<int, List<Seance>>> {
  @override
  Map<int, List<Seance>> build() => {
        0: [
          const Seance(heure: '08:00', fin: '10:00', matiere: 'Mathématiques', salle: 'A101', type: 'Cours', colorIdx: 0),
          const Seance(heure: '10:30', fin: '12:30', matiere: 'Algorithmique', salle: 'B203', type: 'TD', colorIdx: 1),
          const Seance(heure: '14:00', fin: '16:00', matiere: 'Anglais technique', salle: 'C105', type: 'Cours', colorIdx: 5),
        ],
        1: [
          const Seance(heure: '08:00', fin: '10:00', matiere: 'Bases de données', salle: 'Lab1', type: 'TP', colorIdx: 2),
          const Seance(heure: '10:30', fin: '12:30', matiere: 'Réseaux', salle: 'A201', type: 'Cours', colorIdx: 3),
        ],
        2: [
          const Seance(heure: '08:00', fin: '10:00', matiere: 'Algorithmique', salle: 'B203', type: 'Cours', colorIdx: 1),
          const Seance(heure: '14:00', fin: '16:00', matiere: 'SE', salle: 'Lab2', type: 'TP', colorIdx: 4),
        ],
        3: [
          const Seance(heure: '10:30', fin: '12:30', matiere: 'Mathématiques', salle: 'A101', type: 'TD', colorIdx: 0),
          const Seance(heure: '14:00', fin: '16:00', matiere: 'Bases de données', salle: 'B105', type: 'Cours', colorIdx: 2),
        ],
        4: [
          const Seance(heure: '08:00', fin: '10:00', matiere: 'Réseaux', salle: 'Lab1', type: 'TP', colorIdx: 3),
          const Seance(heure: '10:30', fin: '12:30', matiere: 'SE', salle: 'A301', type: 'Cours', colorIdx: 4),
        ],
      };

  /// Ajoute une séance pour un jour donné
  void ajouterSeance(int jour, Seance seance) {
    final current = Map<int, List<Seance>>.from(state);
    current[jour] = List<Seance>.from(current[jour] ?? [])..add(seance);
    state = current;
  }

  /// Supprime une séance par index pour un jour donné
  void supprimerSeance(int jour, int index) {
    final current = Map<int, List<Seance>>.from(state);
    final list = List<Seance>.from(current[jour] ?? []);
    if (index < list.length) {
      list.removeAt(index);
      current[jour] = list;
      state = current;
    }
  }

  /// Remplace tout l'EDT d'un jour
  void definirJour(int jour, List<Seance> seances) {
    final current = Map<int, List<Seance>>.from(state);
    current[jour] = List<Seance>.from(seances);
    state = current;
  }

  List<Seance> seancesDuJour(int jour) => state[jour] ?? [];
}

final edtProvider = NotifierProvider<EdtNotifier, Map<int, List<Seance>>>(
  EdtNotifier.new,
);
