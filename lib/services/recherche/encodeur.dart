import 'dart:math';
import 'dart:typed_data';

/// Transforme un texte en vecteur normalisé. Remplaçable : la recherche ne
/// connaît que cette interface.
abstract interface class EncodeurTexte {
  Future<Float32List> question(String texte);
  Future<Float32List> passage(String texte);
  Future<void> fermer();
}

/// Modèle facultatif, téléchargé puis supprimé à la demande.
abstract interface class ModeleTelechargeable {
  /// `false` là où l'inférence locale n'est pas prise en charge.
  bool get disponible;
  int get octets;
  Future<bool> estInstalle();

  /// Avancement de 0 à 1. Le fichier n'est gardé que si son empreinte est
  /// exacte.
  Stream<double> installer();
  Future<void> supprimer();
  Future<EncodeurTexte> ouvrir();
}

typedef FichierModele = ({String chemin, int octets, String sha256});

/// `intfloat/multilingual-e5-small`, licence MIT, révision figée.
abstract final class E5Small {
  static const revision = '614241f622f53c4eeff9890bdc4f31cfecc418b3';
  static const source =
      'https://huggingface.co/intfloat/multilingual-e5-small/resolve/$revision/';
  static const FichierModele modele = (
    chemin: 'onnx/model_qint8_avx512_vnni.onnx',
    octets: 118346824,
    sha256: 'dd476dd0c2514e9b9be83aeb3853fac0763e0bdf4a71645407587d77c48a2d88',
  );
  static const FichierModele jetons = (
    chemin: 'sentencepiece.bpe.model',
    octets: 5069051,
    sha256: 'cfc8146abe2a0488e9e2a0c56de7952f7c11ab059eca145a0a727afce0db2865',
  );
  static const dimension = 384;

  /// Préfixes imposés par l'entraînement du modèle.
  static String question(String t) => 'query: $t';
  static String passage(String t) => 'passage: $t';
}

/// Moyenne des jetons non masqués, puis normalisation : la sortie du modèle
/// est un vecteur par jeton.
Float32List moyenneNormalisee(List<num> jetons, List<int> masque, int dim) {
  final v = Float64List(dim);
  for (var i = 0; i < masque.length; i++) {
    if (masque[i] == 0) continue;
    for (var j = 0; j < dim; j++) {
      v[j] += jetons[i * dim + j];
    }
  }
  final norme = sqrt(v.fold(0.0, (s, x) => s + x * x));
  return Float32List.fromList([for (final x in v) norme == 0 ? 0 : x / norme]);
}
