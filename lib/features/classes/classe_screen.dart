import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/verre.dart';
import '../../models/fiche.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../auth/providers/session_provider.dart';
import '../scolarite/dossiers/dossiers.dart';
import 'classes_screen.dart';
import 'fil.dart';
import 'notes_classe.dart';
import 'participants.dart';
import 'ressources.dart';
import 'travaux.dart';

/// Une classe et la place qu'y tient la personne connectée.
class ContexteClasse {
  final Fiche classe;
  final UserModel user;
  const ContexteClasse(this.classe, this.user);

  String get id => classe.id;
  bool get archivee => classe.oui('archivee');

  /// Enseignant de cette classe, dans l'espace enseignant.
  bool get prof =>
      user.role == UserRole.enseignant &&
      classe.textes('enseignants').contains(user.uid);
  bool get etudiant => user.role == UserRole.etudiant;

  /// Invite, accepte, exclut, archive.
  bool get gere =>
      prof || (user.role == UserRole.scolarite && user.peut('classes.gerer'));

  String get route => '${routeClasses(user.role)}/$id';
}

class ClasseScreen extends ConsumerWidget {
  final String id;
  const ClasseScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    if (user == null) return const SizedBox.shrink();
    final accueil = routeClasses(user.role);
    final valeur = ref.watch(classeProvider(id));
    final classe = valeur.valueOrNull;
    if (classe == null) {
      return Scaffold(
        appBar: barreApp(t('Classe'), accueil: accueil),
        body: VueAsync(
          valeur: valeur,
          reessayer: () => ref.invalidate(classeProvider(id)),
          contenu: (_) => EtatVide(
              icone: Icons.groups_rounded,
              titre: t('Classe introuvable'),
              message: t('Vous n\'en faites peut-être plus partie.')),
        ),
      );
    }
    final c = ContexteClasse(classe, user);
    // La scolarité suit l'organisation, pas les travaux ni les notes.
    final onglets = <(String, Widget)>[
      (t('Fil'), FilClasse(c)),
      if (c.prof || c.etudiant) (t('Travaux'), TravauxClasse(c)),
      (t('Participants'), ParticipantsClasse(c)),
      if (c.prof || c.etudiant) (t('Notes'), NotesClasse(c)),
      if (c.prof || c.etudiant) (t('Ressources'), RessourcesClasse(c)),
    ];
    return DefaultTabController(
      length: onglets.length,
      child: Scaffold(
        appBar: barreApp(classe.texte('nom'), accueil: accueil, actions: [
          if (c.gere) _Actions(c),
          const SizedBox(width: 4),
        ]),
        body: Column(children: [
          if (c.archivee)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: BandeauInfo(
                  t('Classe archivée : tout reste lisible, rien ne s\'y ajoute.'),
                  icone: Icons.inventory_2_rounded),
            ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            tabs: [for (final (nom, _) in onglets) Tab(text: nom)],
          ),
          Expanded(
              child: TabBarView(children: [for (final (_, w) in onglets) w])),
        ]),
      ),
    );
  }
}

class _Actions extends ConsumerWidget {
  final ContexteClasse c;
  const _Actions(this.c);

  Future<void> _archiver(BuildContext context) async {
    final archiver = !c.archivee;
    await ouvrirFormulaire(
      context,
      titre: archiver ? t('Archiver cette classe ?') : t('Rouvrir la classe ?'),
      message: archiver
          ? t('Le contenu et les notes restent lisibles. Le code d\'invitation cesse de fonctionner.')
          : t('Les enseignants pourront de nouveau y publier.'),
      champs: (_) => const [],
      bouton: archiver ? t('Archiver') : t('Rouvrir'),
      action: 'classe.archiver',
      donnees: (_) => {'classeId': c.id, 'archivee': archiver},
      succes: archiver ? t('Classe archivée') : t('Classe rouverte'),
    );
  }

  Future<void> _modifier(BuildContext context) => ouvrirFormulaire(
        context,
        titre: t('Réglages de la classe'),
        champs: (_) => [
          ChampTexte('nom', t('Nom de la classe'),
              initiale: c.classe.texte('nom'), max: 120),
          ChampTexte('groupes', t('Groupes'),
              initiale: c.classe.textes('groupes').join(', '),
              requis: false,
              aide: t('Séparés par des virgules : TD1, TD2.')),
          ChampOui('ouverte', t('Accepter de nouveaux étudiants'),
              initiale: c.classe.oui('ouverte')),
          ChampOui('reservePromo', t('Réserver à la promotion de la matière'),
              initiale: c.classe.oui('reservePromo')),
          ChampOui('approbation', t('Valider chaque demande'),
              initiale: c.classe.oui('approbation')),
        ],
        bouton: t('Enregistrer'),
        action: 'classe.modifier',
        donnees: (v) => {
          'classeId': c.id,
          ...v,
          'groupes': lireGroupes(v['groupes']),
        },
        succes: t('Réglages enregistrés'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        if (!c.archivee)
          IconButton(
            tooltip: t('Inviter des étudiants'),
            onPressed: () =>
                ouvrirPanneau<void>(context, (_) => InvitationClasse(c.id)),
            icon: const Icon(Icons.qr_code_2_rounded),
          ),
        PopupMenuButton<void>(
          tooltip: t('Plus d\'actions'),
          itemBuilder: (_) => [
            if (!c.archivee)
              PopupMenuItem(
                  onTap: () => _modifier(context),
                  child: Text(t('Réglages de la classe'))),
            PopupMenuItem(
                onTap: () => _archiver(context),
                child: Text(c.archivee ? t('Rouvrir') : t('Archiver'))),
          ],
        ),
      ]);
}

/// Code, lien et QR d'une classe. En créer un nouveau éteint le précédent.
class InvitationClasse extends ConsumerStatefulWidget {
  final String classeId;
  const InvitationClasse(this.classeId, {super.key});

  @override
  ConsumerState<InvitationClasse> createState() => _InvitationClasseState();
}

class _InvitationClasseState extends ConsumerState<InvitationClasse> {
  bool _envoi = false;

  Future<void> _operation(String operation) async {
    setState(() => _envoi = true);
    try {
      await appelerServeur(context, ref, 'classe.code',
          {'classeId': widget.classeId, 'operation': operation});
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = ref
        .watch(
            dossierEtabProvider('classes/${widget.classeId}/prive/invitation'))
        .valueOrNull;
    final code = i?.texte('code') ?? '';
    final expire = i?.date('expireLe');
    final valide = code.isNotEmpty &&
        (expire?.isAfter(ref.read(horlogeProvider)()) ?? false);
    final lien = Uri.parse(AppConfig.adressePublique)
        .replace(path: AppRoutes.classesEtudiant, queryParameters: {
      'code': code,
      'etablissement': ref.watch(institutionIdProvider),
    }).toString();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('Inviter des étudiants'),
              style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor)),
          const SizedBox(height: 8),
          Text(t('Ce code ne donne accès qu\'à cette classe, aux étudiants déjà inscrits dans l\'établissement.'),
              style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: context.textSecondaryColor)),
          const SizedBox(height: 16),
          if (valide) ...[
            Semantics(
              label: t('Code de la classe : {code}', {'code': code}),
              excludeSemantics: true,
              child: Text(code,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: 32,
                      letterSpacing: 6,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor)),
            ),
            const SizedBox(height: 4),
            Text(t('Valable jusqu\'au {date}', {'date': momentDe(expire)}),
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 12, color: context.textSecondaryColor)),
            const SizedBox(height: 16),
            // Sans adresse publique connue, un lien ne mènerait nulle part.
            if (AppConfig.adressePublique.isNotEmpty) ...[
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16)),
                  child: QrImageView(
                      data: lien,
                      size: 180,
                      semanticsLabel: t('QR d\'invitation à la classe')),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: lien));
                    if (context.mounted) {
                      afficherMessage(context, t('Lien copié'));
                    }
                  },
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: Text(t('Copier le lien'))),
              const SizedBox(height: 8),
            ],
          ] else ...[
            BandeauInfo(
                code.isEmpty ? t('Aucun code actif.') : t('Ce code a expiré.')),
            const SizedBox(height: 12),
          ],
          OutlinedButton(
              onPressed: _envoi ? null : () => _operation('renouveler'),
              child: Text(valide
                  ? t('Remplacer par un nouveau code')
                  : t('Créer un code de 14 jours'))),
          if (valide)
            TextButton(
                onPressed: _envoi ? null : () => _operation('revoquer'),
                child: Text(t('Révoquer le code'),
                    style: TextStyle(color: context.encre(AppColors.danger)))),
        ],
      ),
    );
  }
}
