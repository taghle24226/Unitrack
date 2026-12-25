part of '../responsive_scaffold.dart';

/// Écran du dessus, pour masquer la barre sous un panneau et ne pas perdre une
/// saisie en changeant de page.
class SuiviEcrans extends NavigatorObserver {
  final panneaux = ValueNotifier(0);
  final _pile = <Route<dynamic>>[];

  Route<dynamic>? get dessus => _pile.lastOrNull;

  void _changer(Route<dynamic>? retiree, Route<dynamic>? ajoutee) {
    _pile.remove(retiree);
    if (ajoutee != null) _pile.add(ajoutee);
    final n = _pile.whereType<PopupRoute<dynamic>>().length;
    // L'observateur est parfois appelé pendant la construction.
    WidgetsBinding.instance.addPostFrameCallback((_) => panneaux.value = n);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? precedente) =>
      _changer(null, route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? precedente) =>
      _changer(route, null);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? precedente) =>
      _changer(route, null);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _changer(oldRoute, newRoute);
}

final suiviEcransProvider = Provider((_) => SuiviEcrans());

/// Prévient d'un changement de page, jamais pendant une construction : un
/// changement de langue recrée le routeur au milieu d'une image.
class _PageCourante extends ChangeNotifier {
  final Listenable _source;
  bool _ferme = false;
  _PageCourante(this._source) {
    _source.addListener(_prevenir);
  }

  void _prevenir() {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      return notifyListeners();
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_ferme) notifyListeners();
    });
  }

  @override
  void dispose() {
    _ferme = true;
    _source.removeListener(_prevenir);
    super.dispose();
  }
}

final _pageCouranteProvider = Provider((ref) {
  final page = _PageCourante(ref.watch(routerProvider).routerDelegate);
  ref.onDispose(page.dispose);
  return page;
});
