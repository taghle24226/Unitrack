import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_routes.dart';

/// Dossier commercial suivi sans compte. [cle] n'ouvre que celui-ci.
typedef Dossier = ({String id, String cle});

String adresseDossier(Dossier d) => Uri(
    path: AppRoutes.suiviDemande,
    queryParameters: {'dossier': d.id, 'cle': d.cle}).toString();

/// Dossiers ouverts sur cet appareil, pour les retrouver.
class DossiersNotifier extends Notifier<List<Dossier>> {
  static const _cle = 'dossiers_commerciaux';

  @override
  List<Dossier> build() {
    _lire();
    return const [];
  }

  Future<void> _lire() async {
    final l = (await SharedPreferences.getInstance()).getStringList(_cle);
    if (l == null || l.isEmpty) return;
    state = [
      for (final d in l)
        if (d.split('|') case [final id, final cle]) (id: id, cle: cle),
    ];
  }

  Future<void> garder(Dossier d) async {
    if (state.contains(d)) return;
    state = [d, ...state].take(5).toList();
    await (await SharedPreferences.getInstance())
        .setStringList(_cle, [for (final x in state) '${x.id}|${x.cle}']);
  }
}

final dossiersProvider =
    NotifierProvider<DossiersNotifier, List<Dossier>>(DossiersNotifier.new);
