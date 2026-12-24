import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../../models/parse.dart';
import '../../../models/user_model.dart';
import '../../../services/auth_service.dart';

final authServiceProvider = Provider(
  (ref) => AuthService(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  ),
);

final _uidProvider =
    StreamProvider<String?>((ref) => ref.watch(authServiceProvider).uidStream);

// Par compte : une fiche ne survit jamais au changement d'utilisateur.
final _identiteProvider = StreamProvider.autoDispose.family<Identite?, String>(
    (ref, uid) => ref.watch(authServiceProvider).identiteStream(uid));

final _appartenancesDe = StreamProvider.autoDispose
    .family<List<Appartenance>, String>((ref, uid) => ref
        .watch(firestoreProvider)
        .collectionGroup('members')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((s) => [
              for (final d in s.docs)
                if (d.reference.parent.parent case final inst?)
                  Appartenance.fromMap(d.data(), inst.id),
            ]..sort((a, b) => a.etablissement.compareTo(b.etablissement))));

final _equipeProvider = StreamProvider.autoDispose.family<Set<String>, String>(
    (ref, uid) => ref
        .watch(firestoreProvider)
        .doc('plateforme/v1/equipe/$uid')
        .snapshots()
        .map((d) => d.data()?['actif'] == true
            ? lireTextes(d.data()!['permissions']).toSet()
            : const <String>{}));

/// Établissement et espace choisis par chaque compte sur cet appareil.
/// [changement] ferme les écrans et les flux avant d'ouvrir le suivant.
typedef EtatContexte = ({Map<String, String> choix, bool changement});

class ContexteNotifier extends Notifier<EtatContexte> {
  static const _cle = 'contexte_par_compte';

  @override
  EtatContexte build() => (choix: const {}, changement: false);

  Future<void> init() async {
    final texte = (await SharedPreferences.getInstance()).getString(_cle);
    if (texte == null) return;
    try {
      state = (
        choix: Map<String, String>.from(jsonDecode(texte) as Map),
        changement: false
      );
    } catch (_) {
      // Réglage illisible : le choix sera redemandé.
    }
  }

  /// Ouvre un établissement. Pendant deux images, plus aucun établissement
  /// n'est actif : les écrans se ferment et leurs flux s'arrêtent, si bien que
  /// rien de l'ancien ne s'affiche dans le nouveau.
  Future<void> ouvrir(String uid, String institutionId, UserRole espace) async {
    final choix = {...state.choix, uid: '$institutionId|${espace.name}'};
    state = (choix: state.choix, changement: true);
    await SchedulerBinding.instance.endOfFrame;
    await SchedulerBinding.instance.endOfFrame;
    state = (choix: choix, changement: false);
    await (await SharedPreferences.getInstance())
        .setString(_cle, jsonEncode(choix));
  }

  /// Revient à la liste des établissements.
  Future<void> fermer(String uid) async {
    state = (choix: {...state.choix, uid: '|'}, changement: false);
  }
}

final contexteProvider =
    NotifierProvider<ContexteNotifier, EtatContexte>(ContexteNotifier.new);

/// Appartenances du compte connecté, demandes en attente comprises.
final appartenancesProvider = Provider<AsyncValue<List<Appartenance>>>((ref) {
  final uid = ref.watch(_uidProvider).valueOrNull;
  return uid == null ? const AsyncData([]) : ref.watch(_appartenancesDe(uid));
});

/// Compte connecté dans l'établissement ouvert, `null` hors session.
///
/// `institutionId` est vide tant qu'aucun établissement n'est choisi : avec
/// plusieurs appartenances, l'application ne devine jamais lequel ouvrir.
final currentUserProvider = Provider<AsyncValue<UserModel?>>((ref) {
  final uidAsync = ref.watch(_uidProvider);
  if (uidAsync.hasError) {
    return AsyncError(uidAsync.error!, uidAsync.stackTrace!);
  }
  if (!uidAsync.hasValue) return const AsyncLoading();
  final uid = uidAsync.value;
  if (uid == null) return const AsyncData(null);

  final identite = ref.watch(_identiteProvider(uid));
  final appartenances = ref.watch(_appartenancesDe(uid));
  final equipe = ref.watch(_equipeProvider(uid));
  final contexte = ref.watch(contexteProvider);
  if (contexte.changement) return const AsyncLoading();
  for (final s in <AsyncValue<Object?>>[identite, appartenances]) {
    if (s.hasError && !s.hasValue) return AsyncError(s.error!, s.stackTrace!);
    if (!s.hasValue) return const AsyncLoading();
  }
  // Une panne de cette lecture ferme la console, pas l'application.
  if (!equipe.hasValue && !equipe.hasError) return const AsyncLoading();

  final actives = [
    for (final a in appartenances.requireValue)
      if (a.active(DateTime.now())) a,
  ];
  final [voulu, espace] = (contexte.choix[uid] ?? '').contains('|')
      ? contexte.choix[uid]!.split('|')
      : const ['', ''];
  // Un choix explicite « aucun » ('|') laisse la liste affichée.
  final ouverte = actives.where((a) => a.institutionId == voulu).firstOrNull ??
      (contexte.choix[uid] != '|' && actives.length == 1
          ? actives.single
          : null);
  final moi = identite.value;
  final membre = ouverte?.membre;
  final espaces = UserModel.espacesDe(membre?.roles ?? const {});
  return AsyncData(UserModel(
    uid: uid,
    email: moi?.email ?? membre?.email ?? '',
    prenom: membre?.prenom ?? moi?.prenom ?? '',
    nom: membre?.nom ?? moi?.nom ?? '',
    role: espaces.where((e) => e.name == espace).firstOrNull ??
        espaces.firstOrNull ??
        UserRole.etudiant,
    institutionId: ouverte?.institutionId ?? '',
    filiere: membre?.filiere ?? '',
    niveau: membre?.niveau ?? '',
    createdAt: membre?.createdAt ?? dateInconnue,
    roles: membre?.roles ?? const {},
    droits: membre?.droits ?? const {},
    cibles: membre?.cibles ?? const [],
    classes: membre?.classes ?? const [],
    campus: membre?.campus ?? const [],
    campusId: membre?.campusId ?? '',
    groupe: membre?.groupe ?? '',
    matricule: membre?.matricule ?? '',
    emailVerifie: membre?.emailVerifie ?? false,
    plateforme: equipe.valueOrNull ?? const {},
  ));
});

/// Relance la lecture de la session après une erreur.
void relireSession(WidgetRef ref) {
  ref.invalidate(_uidProvider);
  ref.invalidate(_identiteProvider);
  ref.invalidate(_appartenancesDe);
}
