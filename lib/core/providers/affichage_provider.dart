import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Préférences d'affichage. Elles s'ajoutent aux réglages du système : le
/// système d'iOS n'indique pas « Réduire la transparence » aux applications
/// Flutter.
typedef PrefsAffichage = ({bool sansTransparence, bool sansAnimations});

class PrefsAffichageNotifier extends Notifier<PrefsAffichage> {
  static const _transparence = 'sans_transparence';
  static const _animations = 'sans_animations';

  @override
  PrefsAffichage build() => (sansTransparence: false, sansAnimations: false);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    state = (
      sansTransparence: prefs.getBool(_transparence) ?? false,
      sansAnimations: prefs.getBool(_animations) ?? false,
    );
  }

  Future<void> definir({bool? sansTransparence, bool? sansAnimations}) async {
    state = (
      sansTransparence: sansTransparence ?? state.sansTransparence,
      sansAnimations: sansAnimations ?? state.sansAnimations,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_transparence, state.sansTransparence);
    await prefs.setBool(_animations, state.sansAnimations);
  }
}

final prefsAffichageProvider =
    NotifierProvider<PrefsAffichageNotifier, PrefsAffichage>(
        PrefsAffichageNotifier.new);

/// Passe à `true` si l'appareil peine à dessiner le flou : l'interface devient
/// opaque jusqu'à la fin de la session.
///
/// Seul le temps de rasterisation compte : c'est lui que le flou allonge. En
/// debug les mesures ne veulent rien dire, elles sont ignorées.
class AppareilLent extends Notifier<bool> {
  static const _fenetre = 180;
  static const _budget = Duration(milliseconds: 24);

  /// Part d'images trop lentes à partir de laquelle le flou est coupé.
  static const _tolerance = 0.25;

  final _lentes = <bool>[];

  @override
  bool build() {
    if (!kDebugMode) {
      SchedulerBinding.instance.addTimingsCallback(_mesurer);
      ref.onDispose(
          () => SchedulerBinding.instance.removeTimingsCallback(_mesurer));
    }
    return false;
  }

  void _mesurer(List<FrameTiming> images) =>
      ajouter(images.map((i) => i.rasterDuration));

  @visibleForTesting
  void ajouter(Iterable<Duration> durees) {
    if (state) return;
    _lentes.addAll(durees.map((d) => d > _budget));
    if (_lentes.length < _fenetre) return;
    final part = _lentes.where((l) => l).length / _lentes.length;
    _lentes.clear();
    if (part > _tolerance) state = true;
  }
}

final appareilLentProvider =
    NotifierProvider<AppareilLent, bool>(AppareilLent.new);
