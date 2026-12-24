import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_colors.dart';
import '../providers/donnees_providers.dart';
import '../providers/firebase_providers.dart';

/// Logo d'un établissement, `null` s'il n'en a pas ou s'il n'est pas lisible.
final logoProvider = StreamProvider.autoDispose.family<Uint8List?, String>(
    (ref, institutionId) => institutionId.isEmpty
        ? Stream.value(null)
        : ref
            .watch(firestoreProvider)
            .doc('institutions/$institutionId/identite/logo')
            .snapshots()
            .map((d) => switch (d.data()?['png']) {
                  final String png => base64Decode(png),
                  _ => null,
                }));

/// Logo sur fond blanc, ou une icône. Un logo sombre reste ainsi lisible dans
/// le thème sombre.
class LogoEtablissement extends ConsumerWidget {
  final String institutionId;
  final double taille;
  const LogoEtablissement(this.institutionId, {super.key, this.taille = 40});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logo = ref.watch(logoProvider(institutionId)).valueOrNull;
    final icone = Icon(Icons.apartment_rounded,
        size: taille * 0.6, color: context.accent);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: taille,
        child: logo == null
            ? icone
            : ClipRRect(
                borderRadius: BorderRadius.circular(taille * 0.25),
                child: ColoredBox(
                  color: Colors.white,
                  child: Padding(
                    padding: EdgeInsets.all(taille * 0.08),
                    child: Image.memory(logo,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) => icone),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Réduit une image à 256 points de côté et la convertit en PNG. Lève une
/// erreur si le fichier n'est pas une image.
Future<String> preparerLogo(Uint8List octets) async {
  final tampon = await ui.ImmutableBuffer.fromUint8List(octets);
  final codec =
      await ui.instantiateImageCodecWithSize(tampon, getTargetSize: (l, h) {
    final grand = l > h ? l : h;
    if (grand <= 256) return const ui.TargetImageSize();
    return l > h
        ? const ui.TargetImageSize(width: 256)
        : const ui.TargetImageSize(height: 256);
  });
  final image = (await codec.getNextFrame()).image;
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  codec.dispose();
  return base64Encode(png!.buffer.asUint8List());
}

/// Logo de l'établissement ouvert, pour un document. Son absence ou une panne
/// de réseau n'empêche pas de créer le document.
Future<Uint8List?> lireLogo(WidgetRef ref) async {
  final id = ref.read(institutionIdProvider);
  if (id.isEmpty) return null;
  try {
    final d = await ref
        .read(firestoreProvider)
        .doc('institutions/$id/identite/logo')
        .get()
        .timeout(const Duration(seconds: 3));
    final png = d.data()?['png'];
    return png is String ? base64Decode(png) : null;
  } catch (_) {
    return null;
  }
}
