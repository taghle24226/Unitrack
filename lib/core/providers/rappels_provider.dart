import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/user_model.dart';
import '../../services/rappels_service.dart';
import '../l10n/langue.dart';
import '../utils/dates.dart';
import 'accueil_providers.dart';
import 'donnees_providers.dart';
import 'settings_provider.dart';

final planificateurProvider =
    Provider<PlanificateurRappels>((_) => RappelsSysteme());

/// Rappels facultatifs, désactivés tant que l'étudiant ne les demande pas.
class RappelsActifs extends Notifier<bool> {
  static const _cle = 'rappels_echeances';

  @override
  bool build() => false;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_cle) ?? false;
  }

  /// Renvoie `false` si le système a refusé l'autorisation.
  Future<bool> definir(bool actif) async {
    if (actif &&
        !await ref.read(planificateurProvider).demanderAutorisation()) {
      return false;
    }
    state = actif;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_cle, actif);
    return true;
  }
}

final rappelsActifsProvider =
    NotifierProvider<RappelsActifs, bool>(RappelsActifs.new);

/// Rappels voulus à cet instant. Vide sans étudiant connecté : la déconnexion
/// les annule tous. `null` tant que les données ne sont pas chargées, pour ne
/// rien annuler à tort.
final rappelsVoulusProvider = Provider.autoDispose<List<Rappel>?>((ref) {
  final session = ref.watch(currentUserProvider);
  if (!session.hasValue) return null;
  final user = session.value;
  if (user?.role != UserRole.etudiant || !ref.watch(rappelsActifsProvider)) {
    return const [];
  }
  ref.watch(localeProvider);
  // Le texte donne l'heure de l'établissement.
  ref.watch(fuseauProvider);
  final devoirs = ref.watch(devoirsARendreProvider).valueOrNull;
  if (devoirs == null) return null;
  return rappelsPour(
    devoirs,
    ref.read(horlogeProvider)(),
    titre: (d) => d.titre,
    texte: (d, heures) => t('À rendre avant le {date}. Il reste {n} h.',
        {'date': dateHeure(d.deadline), 'n': heures}),
  );
});

/// Garde les rappels du système à jour tant que l'application est ouverte.
final synchroRappelsProvider = Provider.autoDispose<void>((ref) {
  final systeme = ref.watch(planificateurProvider);
  if (!systeme.disponible) return;
  final voulus = ref.watch(rappelsVoulusProvider);
  if (voulus == null) return;
  // L'une après l'autre : deux synchronisations croisées se gêneraient.
  final file = ref.read(_fileProvider);
  file.suite = file.suite
      .then((_) => synchroniserRappels(systeme, voulus))
      .catchError((Object e) => debugPrint('Rappels non synchronisés : $e'));
});

class _File {
  Future<void> suite = Future.value();
}

final _fileProvider = Provider((_) => _File());
