import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/router.dart';
import '../../core/utils/libelles.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/logo.dart';
import '../../core/widgets/ui.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../auth/providers/session_provider.dart';

/// Libellé d'un espace.
String libelleEspace(UserRole espace) => switch (espace) {
      UserRole.etudiant => t('Espace étudiant'),
      UserRole.enseignant => t('Espace enseignant'),
      UserRole.scolarite => t('Administration'),
    };

/// Établissements de la personne connectée. Rien n'est ouvert sans son choix
/// quand il y en a plusieurs.
class EtablissementsScreen extends ConsumerWidget {
  const EtablissementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leading: user != null && user.institutionId.isNotEmpty
            ? AppBackButton(accueil: accueilDe(user.role))
            : null,
        title: Text(t('Mes établissements')),
        actions: [
          IconButton(
            tooltip: t('Paramètres'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.ouvrir(AppRoutes.settings),
          ),
          IconButton(
            tooltip: t('Se déconnecter'),
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => seDeconnecter(context, ref),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: VueAsync(
        valeur: ref.watch(appartenancesProvider),
        reessayer: () => relireSession(ref),
        contenu: (liste) => user == null
            ? const SizedBox.shrink()
            : _page(context, ref, user, liste),
      ),
    );
  }

  Widget _page(BuildContext context, WidgetRef ref, UserModel user,
      List<Appartenance> liste) {
    final maintenant = DateTime.now();
    final ouvrables = [
      for (final a in liste)
        if (a.active(maintenant)) a,
    ];
    final autres = [
      for (final a in liste)
        if (!a.active(maintenant) && a.membre.statut != 'parti') a,
    ];
    return ListView(
      padding: margesPage(context),
      children: [
        if (user.plateforme.isNotEmpty) ...[
          LigneDonnee(
            icone: Icons.space_dashboard_rounded,
            titre: t('Console UniTrack'),
            detail: t('Établissements, contrats, factures et assistance'),
            onTap: () => context.go(AppRoutes.console),
          ),
          const SizedBox(height: 20),
        ],
        for (final a in ouvrables) ...[
          _Etablissement(a, ouvert: a.institutionId == user.institutionId),
          const SizedBox(height: 10),
        ],
        for (final a in autres) ...[
          LigneDonnee(
            icone: Icons.apartment_rounded,
            titre: a.etablissement,
            detail: switch (a.membre.statut) {
              'enAttente' =>
                t('Votre demande attend la validation de l\'établissement.'),
              'refuse' => t('Votre demande n\'a pas été acceptée.'),
              'suspendu' =>
                t('Votre accès est suspendu. Contactez l\'établissement.'),
              _ => t('Cet accès n\'est pas ouvert actuellement.'),
            },
            etiquettes: [
              if (a.membre.statut != 'actif') EtiquetteEtat(a.membre.statut),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (liste.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: EtatVide(
              icone: Icons.apartment_rounded,
              titre: t('Aucun établissement'),
              message: t(
                  'Entrez le code remis par votre établissement, ou ouvrez le lien de l\'invitation reçue.'),
            ),
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => context.ouvrir(AppRoutes.rejoindre),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text(t('Rejoindre un établissement')),
        ),
      ],
    );
  }
}

class _Etablissement extends ConsumerWidget {
  final Appartenance a;
  final bool ouvert;
  const _Etablissement(this.a, {required this.ouvert});

  Future<void> _ouvrir(WidgetRef ref, UserRole espace) async {
    // Cette page se ferme pendant le changement : le routeur, lui, reste.
    final routeur = ref.read(routerProvider);
    await ref
        .read(contexteProvider.notifier)
        .ouvrir(a.membre.uid, a.institutionId, espace);
    routeur.go(accueilDe(espace));
  }

  Future<void> _quitter(BuildContext context, WidgetRef ref) async {
    if (!await confirmer(
      context,
      titre: t('Quitter cet établissement ?'),
      message: t(
          'Vous n\'aurez plus accès à « {nom} ». Vos notes et vos travaux y restent.',
          {'nom': a.etablissement}),
      action: t('Quitter'),
      danger: true,
    )) {
      return;
    }
    if (!context.mounted) return;
    try {
      await appelerServeur(
          context, ref, 'adhesion.quitter', {'institutionId': a.institutionId});
      if (context.mounted) afficherMessage(context, t('Accès retiré'));
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final espaces = UserModel.espacesDe(a.membre.roles);
    return Carte(
      bordure: ouvert ? context.accent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            LogoEtablissement(a.institutionId),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.etablissement,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimaryColor)),
                  Text(libellesRoles(a.membre.roles),
                      style: TextStyle(
                          fontSize: 13, color: context.textSecondaryColor)),
                ],
              ),
            ),
            if (ouvert) Etiquette(t('Ouvert'), couleur: context.accentFond),
            if (!a.membre.roles.contains('administrateur'))
              PopupMenuButton<void>(
                tooltip: t('Plus d\'actions'),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    onTap: () => _quitter(context, ref),
                    child: Text(t('Quitter cet établissement')),
                  ),
                ],
              ),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in espaces)
              FilledButton.tonalIcon(
                onPressed: () => _ouvrir(ref, e),
                icon: Icon(
                    switch (e) {
                      UserRole.etudiant => Icons.school_rounded,
                      UserRole.enseignant => Icons.co_present_rounded,
                      UserRole.scolarite => Icons.account_balance_rounded,
                    },
                    size: 18),
                label: Text(libelleEspace(e)),
              ),
          ]),
        ],
      ),
    );
  }
}
