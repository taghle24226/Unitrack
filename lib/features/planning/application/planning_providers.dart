import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/contexte_provider.dart';
import '../../../models/edt_model.dart';
import '../../../models/promo.dart';

final monEdtProvider = StreamProvider.autoDispose<EdtModel?>((ref) {
  final promo = ref.watch(promoProvider);
  return promo == null
      ? Stream.value(null)
      : ref.watch(repositoryProvider).edt(promo);
});

final tousLesEdtProvider = parUid<EdtModel>((r, _) => r.tousLesEdt());

final edtPromoProvider = StreamProvider.autoDispose
    .family<EdtModel?, Promo>((ref, p) => ref.watch(repositoryProvider).edt(p));
