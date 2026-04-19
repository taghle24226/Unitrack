class NoteModel {
  final String id;
  final String etudiantId;
  final String matiereId;
  final double? td;
  final double? tp;
  final double? examen;
  final double? moyenne;

  const NoteModel({
    required this.id,
    required this.etudiantId,
    required this.matiereId,
    this.td,
    this.tp,
    this.examen,
    this.moyenne,
  });

  factory NoteModel.fromMap(Map<String, dynamic> map, String docId) {
    return NoteModel(
      id: docId,
      etudiantId: map['etudiantId'] ?? '',
      matiereId: map['matiereId'] ?? '',
      td: map['td']?.toDouble(),
      tp: map['tp']?.toDouble(),
      examen: map['examen']?.toDouble(),
      moyenne: map['moyenne']?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() => {
        'etudiantId': etudiantId,
        'matiereId': matiereId,
        if (td != null) 'td': td,
        if (tp != null) 'tp': tp,
        if (examen != null) 'examen': examen,
        if (moyenne != null) 'moyenne': moyenne,
      };
}
