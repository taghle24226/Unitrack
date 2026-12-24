import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Panneau latéral réduit aux icônes, sur grand écran.
class NavigationReduite extends Notifier<bool> {
  static const _cle = 'navigation_reduite';

  @override
  bool build() => false;

  Future<void> init() async {
    state = (await SharedPreferences.getInstance()).getBool(_cle) ?? false;
  }

  Future<void> basculer() async {
    state = !state;
    await (await SharedPreferences.getInstance()).setBool(_cle, state);
  }
}

final navigationReduiteProvider =
    NotifierProvider<NavigationReduite, bool>(NavigationReduite.new);
