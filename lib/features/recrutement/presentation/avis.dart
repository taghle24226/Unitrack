import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/router.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../models/user_model.dart';
import '../../auth/providers/session_provider.dart';
import '../domain/reseau.dart';

/// Page visée par un avis, du côté où il a été reçu.
String routeAvis(Fiche a) {
  final id = a.texte('lien.id');
  final recrute = a.texte('lien.institutionId').isNotEmpty;
  final racine = recrute ? AppRoutes.recrutement : AppRoutes.opportunites;
  return switch (a.texte('lien.ecran')) {
    'offre' => '$racine/offres/$id',
    'disponibilite' => '$racine/enseignants/$id',
    'fil' => '$racine/fils/$id',
    'engagement' => '$racine/missions/$id',
    'recrutement' => '$racine?affecter=$id',
    // Résumé, expiration ou départ : l'onglet concerné.
    _ => a.texte('type') == 'resume' ? '$racine?vue=offres' : racine,
  };
}

/// Ouvre un avis dans le bon établissement et le bon espace, même si la
/// personne travaille ailleurs à cet instant.
Future<void> suivreAvis(BuildContext context, WidgetRef ref, Fiche a) async {
  if (a.texte('type') == 'aide') {
    final (titre, detail) = texteAvis(a);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titre),
        content: SingleChildScrollView(child: TexteLibre(detail)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t('Fermer'))),
        ],
      ),
    );
    return;
  }
  final user = ref.read(currentUserProvider).valueOrNull;
  if (user == null) return;
  final institution = a.texte('lien.institutionId');
  final espace = institution.isEmpty ? UserRole.enseignant : UserRole.scolarite;
  final route = routeAvis(a);
  if (user.role == espace &&
      (institution.isEmpty || user.institutionId == institution)) {
    context.ouvrir(route);
    return;
  }
  final cible = [
    for (final x in ref.read(appartenancesProvider).valueOrNull ??
        const <Appartenance>[])
      if (x.active(DateTime.now()) &&
          UserModel.espacesDe(x.membre.roles).contains(espace) &&
          (institution.isEmpty || x.institutionId == institution))
        x,
  ];
  if (cible.isEmpty) {
    afficherMessage(
        context, t('Vous n\'avez plus accès à l\'espace de cet avis.'),
        erreur: true);
    return;
  }
  // L'établissement déjà ouvert d'abord, s'il a cet espace.
  final vers =
      cible.where((x) => x.institutionId == user.institutionId).firstOrNull ??
          cible.first;
  final routeur = ref.read(routerProvider);
  await ref
      .read(contexteProvider.notifier)
      .ouvrir(user.uid, vers.institutionId, espace);
  routeur.go(route);
}
