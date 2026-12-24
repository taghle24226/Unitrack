import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:path_provider/path_provider.dart';

import 'encodeur.dart';
import 'tokeniseur_e5.dart';

ModeleTelechargeable creerModeleE5() => ModeleE5();

class ModeleE5 implements ModeleTelechargeable {
  final Future<Directory> Function() _dossierParent;
  final String _source;
  final List<FichierModele> _fichiers;

  ModeleE5({
    // Dossier de cache : il n'est pas sauvegardé, et le système peut le vider.
    Future<Directory> Function() dossier = getApplicationCacheDirectory,
    @visibleForTesting String source = E5Small.source,
    @visibleForTesting
    List<FichierModele> fichiers = const [E5Small.jetons, E5Small.modele],
  })  : _dossierParent = dossier,
        _source = source,
        _fichiers = fichiers;

  @override
  bool get disponible => Platform.isAndroid || Platform.isIOS;

  @override
  int get octets => _fichiers.fold(0, (s, f) => s + f.octets);

  Future<Directory> get _dossier async => Directory(
      '${(await _dossierParent()).path}/modeles/e5-small-${E5Small.revision.substring(0, 8)}');

  Future<File> _fichier(FichierModele f) async =>
      File('${(await _dossier).path}/${f.chemin.split('/').last}');

  @override
  Future<bool> estInstalle() async {
    for (final f in _fichiers) {
      final fichier = await _fichier(f);
      if (!await fichier.exists() || await fichier.length() != f.octets) {
        return false;
      }
    }
    return true;
  }

  @override
  Stream<double> installer() async* {
    await (await _dossier).create(recursive: true);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      // La requête ne contient rien de l'utilisateur ni de l'établissement.
      ..userAgent = 'model-download';
    var recus = 0;
    try {
      for (final f in _fichiers) {
        final fichier = await _fichier(f);
        if (await fichier.exists() && await fichier.length() == f.octets) {
          recus += f.octets;
          continue;
        }
        final partiel = File('${fichier.path}.part');
        final sortie = partiel.openWrite();
        final empreinte = _Empreinte();
        final calcul = sha256.startChunkedConversion(empreinte);
        try {
          final reponse =
              await (await client.getUrl(Uri.parse('$_source${f.chemin}')))
                  .close();
          if (reponse.statusCode != 200) {
            throw HttpException('Réponse ${reponse.statusCode}');
          }
          var taille = 0, affiche = 0.0;
          await for (final bloc
              in reponse.timeout(const Duration(seconds: 30))) {
            taille += bloc.length;
            if (taille > f.octets) throw const FormatException('Taille');
            calcul.add(bloc);
            sortie.add(bloc);
            final part = (recus + taille) / octets;
            if (part - affiche >= 0.01) yield affiche = part;
          }
          calcul.close();
          await sortie.flush();
          await sortie.close();
          if (taille != f.octets || empreinte.valeur != f.sha256) {
            throw const FormatException('Empreinte du modèle incorrecte');
          }
          await partiel.rename(fichier.path);
          recus += f.octets;
        } finally {
          // Téléchargement interrompu ou refusé : rien ne reste.
          await sortie.close().catchError((_) {});
          if (await partiel.exists()) await partiel.delete();
        }
      }
      yield 1;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> supprimer() async {
    final dossier = await _dossier;
    if (await dossier.exists()) await dossier.delete(recursive: true);
  }

  @override
  Future<EncodeurTexte> ouvrir() async {
    final jetons =
        TokeniseurE5(await (await _fichier(_fichiers[0])).readAsBytes());
    final session = await OnnxRuntime().createSession(
      (await _fichier(_fichiers[1])).path,
      // Deux fils : l'interface garde de la marge pendant l'indexation.
      options:
          OrtSessionOptions(intraOpNumThreads: 2, providers: [OrtProvider.CPU]),
    );
    return EncodeurE5(jetons, session);
  }
}

class _Empreinte implements Sink<Digest> {
  String? valeur;
  @override
  void add(Digest d) => valeur = d.toString();
  @override
  void close() {}
}

class EncodeurE5 implements EncodeurTexte {
  final TokeniseurE5 _jetons;
  final OrtSession _session;
  EncodeurE5(this._jetons, this._session);

  /// Une inférence à la fois : le modèle occupe déjà plusieurs fils.
  Future<void> _file = Future.value();
  bool _ferme = false;

  @override
  Future<Float32List> question(String t) => _encoder(E5Small.question(t));
  @override
  Future<Float32List> passage(String t) => _encoder(E5Small.passage(t));

  Future<Float32List> _encoder(String texte) {
    final resultat = _file.then((_) => _inferer(texte));
    _file = resultat.then((_) {}, onError: (_) {});
    return resultat;
  }

  Future<Float32List> _inferer(String texte) async {
    if (_ferme) throw StateError('Modèle fermé');
    final ids = _jetons.encoder(texte);
    final masque = List.filled(ids.length, 1);
    final forme = [1, ids.length];
    final entrees = <String, OrtValue>{};
    Map<String, OrtValue> sorties = const {};
    try {
      entrees['input_ids'] =
          await OrtValue.fromList(Int64List.fromList(ids), forme);
      entrees['attention_mask'] =
          await OrtValue.fromList(Int64List.fromList(masque), forme);
      if (_session.inputNames.contains('token_type_ids')) {
        entrees['token_type_ids'] =
            await OrtValue.fromList(Int64List(ids.length), forme);
      }
      sorties = await _session.run(entrees);
      final brut = await sorties.values.first.asFlattenedList();
      return moyenneNormalisee(brut.cast<num>(), masque, E5Small.dimension);
    } finally {
      for (final v in [...entrees.values, ...sorties.values]) {
        await v.dispose();
      }
    }
  }

  @override
  Future<void> fermer() async {
    if (_ferme) return;
    _ferme = true;
    await _file;
    await _session.close();
  }
}
