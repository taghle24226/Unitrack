import 'encodeur.dart';

ModeleTelechargeable creerModeleE5() => const _Absent();

class _Absent implements ModeleTelechargeable {
  const _Absent();
  @override
  bool get disponible => false;
  @override
  int get octets => 0;
  @override
  Future<bool> estInstalle() async => false;
  @override
  Stream<double> installer() => throw UnsupportedError('Modèle indisponible');
  @override
  Future<void> supprimer() async {}
  @override
  Future<EncodeurTexte> ouvrir() =>
      throw UnsupportedError('Modèle indisponible');
}
