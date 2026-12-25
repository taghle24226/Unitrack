import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/providers/contexte_provider.dart';
import '../../../models/message_model.dart';
import '../../../models/salle_chat_model.dart';
import '../../etablissements/application/etablissement_providers.dart';

final mesSallesProvider = parPromo<SalleChatModel>((r, p) => r.salles(p));

final messagesProvider = StreamProvider.autoDispose
    .family<List<MessageModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).messages(id));

final sallesLuesProvider =
    StreamProvider.autoDispose<Map<String, DateTime>>((ref) {
  final uid = uidOuvert(ref);
  return uid == null
      ? Stream.value(const {})
      : ref.watch(repositoryProvider).sallesLues(uid);
});

/// Salle de promotion, une salle par matière, puis les groupes de révision.
/// Les deux premières existent dès que la promotion et ses matières existent.
final sallesProvider =
    Provider.autoDispose<AsyncValue<List<SalleChatModel>>>((ref) {
  final promo = ref.watch(promoProvider);
  final salles = ref.watch(mesSallesProvider);
  final matieres = ref.watch(mesMatieresProvider);
  return combiner([salles, matieres], () {
    if (promo == null) return const <SalleChatModel>[];
    final connues = {for (final s in salles.requireValue) s.id: s};
    SalleChatModel salle(String id, String nom, TypeSalle type) =>
        connues.remove(id) ??
        SalleChatModel(
          id: id,
          nom: nom,
          type: type,
          niveau: promo.niveau,
          filiere: promo.filiere,
          membres: const [],
          accesNiveauxRequis: const [],
        );
    final liste = [
      salle(
          'promo_${promo.id}',
          t('Promo {niveau} {filiere}',
              {'niveau': promo.niveau, 'filiere': promo.filiere}),
          TypeSalle.promo),
      for (final m in matieres.requireValue)
        salle('matiere_${m.id}', m.nom, TypeSalle.matiere),
      ...connues.values,
    ];
    final origine = DateTime(1970);
    return liste
      ..sort((a, b) => (b.dernierMessageAt ?? origine)
          .compareTo(a.dernierMessageAt ?? origine));
  });
});

bool salleNonLue(
    SalleChatModel salle, String? uid, Map<String, DateTime> lues) {
  final dernier = salle.dernierMessageAt;
  if (dernier == null || salle.dernierAuteurId == uid) return false;
  final lu = lues[salle.id];
  return lu == null || dernier.isAfter(lu);
}
