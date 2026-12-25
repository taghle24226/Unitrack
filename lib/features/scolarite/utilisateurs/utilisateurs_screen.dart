import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/listes/liste_serveur.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/droits.dart';
import '../../../models/etablissement_model.dart';
import '../../../models/user_model.dart';
import '../../auth/providers/session_provider.dart';

/// Droits qu'on peut déléguer nommément : ni la direction de l'établissement,
/// ni ceux attachés aux rôles d'étudiant et d'enseignant.
final droitsDelegables = {
  for (final e in Droits.parRole.entries)
    if (e.key != 'etudiant' && e.key != 'enseignant') ...e.value,
}.difference({'parametres.gerer', 'membres.gerer', 'abonnement.gerer'}).toList()
  ..sort();

/// Équipe, enseignants et demandes d'accès.
class UtilisateursScreen extends ConsumerStatefulWidget {
  /// N'affiche que les comptes à valider.
  final bool enAttente;
  const UtilisateursScreen({super.key, this.enAttente = false});

  @override
  ConsumerState<UtilisateursScreen> createState() => _UtilisateursScreenState();
}

class _UtilisateursScreenState extends ConsumerState<UtilisateursScreen>
    with SoumissionMixin {
  late bool _attenteSeule = widget.enAttente;

  Future<void> _statut(UserModel u, String statut) async {
    final (titre, message, action, succes) = switch (statut) {
      'actif' when u.statut == 'enAttente' => (
          t('Valider cet accès ?'),
          t('{nom} ({email}) aura accès à l\'établissement comme {role}. Vérifiez son identité.', {
            'nom': u.nomComplet,
            'email': u.email,
            'role': libellesRoles(u.roles).toLowerCase()
          }),
          t('Valider'),
          t('Accès validé')
        ),
      'actif' => (
          t('Rétablir cet accès ?'),
          t('{nom} retrouvera ses droits.', {'nom': u.nomComplet}),
          t('Rétablir'),
          t('Accès rétabli')
        ),
      'refuse' => (
          t('Refuser cette demande ?'),
          t('{nom} n\'aura pas accès à l\'établissement.',
              {'nom': u.nomComplet}),
          t('Refuser'),
          t('Demande refusée')
        ),
      _ => (
          t('Suspendre cet accès ?'),
          t('{nom} perd l\'accès immédiatement, sur tous ses appareils. Ses données sont conservées.',
              {'nom': u.nomComplet}),
          t('Suspendre'),
          t('Accès suspendu')
        ),
    };
    if (!await confirmer(context,
            titre: titre,
            message: message,
            action: action,
            danger: statut != 'actif') ||
        !mounted) {
      return;
    }
    await soumettre(
        () => appelerServeur(context, ref, 'membre.statut', {
              'institutionId': ref.read(institutionIdProvider),
              'uid': u.uid,
              'statut': statut,
            }),
        succes: succes,
        enLigne: true);
  }

  List<(String, String)> _campus() => [
        for (final s
            in ref.read(structuresProvider).valueOrNull ?? const <Structure>[])
          if (s.type == 'campus') (s.id, s.nom),
      ];

  List<Champ> _champsRoles(Valeurs v, {UserModel? membre}) {
    final campus = _campus();
    final roles = (v['roles'] as Set<String>?) ?? membre?.roles ?? const {};
    final deja = Droits.de(roles, const []);
    return [
      ChampPlusieurs('roles', t('Rôles'),
          initiale: membre?.roles.where((r) => r != 'etudiant') ?? const [],
          options: [for (final r in rolesPersonnel) (r, libelleRole(r))]),
      if (campus.isNotEmpty)
        ChampPlusieurs('campus', t('Limiter à des campus'),
            requis: false,
            aide: t('Sans choix, la personne agit sur tout l\'établissement.'),
            initiale: membre?.campus ?? const [],
            options: campus),
      ChampPlusieurs('droits', t('Droits supplémentaires'),
          requis: false,
          initiale: membre?.droits
                  .difference(Droits.de(membre.roles, const []))
                  .where(droitsDelegables.contains) ??
              const [],
          options: [
            for (final d in droitsDelegables)
              if (!deja.contains(d)) (d, libelleDroit(d)),
          ]),
    ];
  }

  Map<String, Object?> _donneesRoles(Valeurs v, {bool etudiant = false}) => {
        'institutionId': ref.read(institutionIdProvider),
        'roles': [...v['roles']! as Set<String>, if (etudiant) 'etudiant'],
        'campus': [...(v['campus'] as Set<String>?) ?? const <String>{}],
        'droits': [...v['droits']! as Set<String>],
      };

  Future<void> _inviter() => ouvrirFormulaire(
        context,
        titre: t('Inviter une personne'),
        message: t(
            'Elle recevra un lien valable quelques jours, utilisable seulement avec cette adresse.'),
        champs: (v) => [
          ChampTexte('prenom', t('Prénom'), max: 100),
          ChampTexte('nom', t('Nom'), max: 100),
          ChampTexte('email', t('Email'), email: true),
          ..._champsRoles(v),
        ],
        bouton: t('Envoyer l\'invitation'),
        action: 'membre.inviter',
        donnees: (v) => {
          ..._donneesRoles(v),
          'prenom': '${v['prenom']}'.trim(),
          'nom': '${v['nom']}'.trim(),
          'email': '${v['email']}'.trim(),
        },
        succes: t('Invitation préparée'),
      );

  Future<void> _modifier(UserModel u) => ouvrirFormulaire(
        context,
        titre: u.nomComplet,
        message: t('Le changement s\'applique immédiatement.'),
        champs: (v) => [
          ..._champsRoles(v, membre: u),
          ChampDate('du', t('Accès à partir du'), requis: false),
          ChampDate('au', t('Accès jusqu\'au'), requis: false),
        ],
        bouton: t('Enregistrer'),
        action: 'membre.roles',
        donnees: (v) => {
          ..._donneesRoles(v, etudiant: u.estEtudiant),
          'uid': u.uid,
          'accesDu': v['du'],
          'accesAu': v['au'],
        },
        succes: t('Accès modifié'),
      );

  @override
  Widget build(BuildContext context) {
    final moi = ref.watch(currentUserProvider).valueOrNull;
    final gere = moi?.peut('membres.gerer') ?? false;
    final code =
        ref.watch(etablissementProvider.select((e) => e.valueOrNull?.code)) ??
            '';
    final enAttente = ref.watch(comptesEnAttenteProvider);
    final nombre = ref.watch(totalListeProvider(membresEnAttente)).valueOrNull;
    return PageListe(
      titre: t('Équipe et accès'),
      accueil: AppRoutes.dashboardScolarite,
      boutonFlottant: gere
          ? FloatingActionButton.extended(
              onPressed: _inviter,
              icon: const Icon(Icons.person_add_alt_rounded),
              label: Text(t('Inviter')),
            )
          : null,
      body: VueAsync(
        valeur: enAttente,
        reessayer: () => ref.invalidate(comptesEnAttenteProvider),
        contenu: (attente) {
          final entete = _entete(attente, nombre ?? attente.length, code);
          if (_attenteSeule) {
            return ListView(
              padding: margesPage(context, sousBarre: true),
              children: [
                ...entete,
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _attenteSeule = false),
                    child: Text(t('Voir tous les accès')),
                  ),
                ),
              ],
            );
          }
          return ListeServeur(
            source: SourceListe(
                'acces',
                RequeteListe('members', filtres: const {
                  'statut': ['actif', 'suspendu'],
                }),
                [
                  FiltreServeur('roles', t('Rôle'), [
                    for (final r in [...rolesPersonnel, 'etudiant'])
                      (r, libelleRole(r)),
                  ]),
                  FiltreServeur('statut', t('État'), [
                    for (final s in ['actif', 'suspendu'])
                      (s, etatAffiche(s).$1),
                  ]),
                ]),
            entete: entete,
            vide: EtatVide(
                icone: Icons.people_outline_rounded,
                titre: t('Aucun autre accès'),
                message: gere
                    ? t('Invitez votre équipe et vos enseignants.')
                    : null),
            ligne: (context, f) => _ligne(
                UserModel.fromMap(f.donnees, uid: f.id), gere, moi?.uid ?? ''),
          );
        },
      ),
    );
  }

  List<Widget> _entete(List<UserModel> enAttente, int nombre, String code) => [
        if (code.isNotEmpty) ...[
          CarteInfos(lignes: [
            (t('Code de l\'établissement'), code),
          ]),
          const SizedBox(height: 6),
          Text(t('Remettez ce code aux étudiants et aux enseignants : ils demandent l\'accès, vous validez.'),
              style:
                  TextStyle(fontSize: 12.5, color: context.textSecondaryColor)),
          // Sans adresse publique connue, un lien ne mènerait nulle part.
          if (AppConfig.adressePublique.isNotEmpty)
            Wrap(spacing: 4, children: [
              _LienPublic(t('Lien d\'adhésion'), AppRoutes.rejoindre, code),
              _LienPublic(
                  t('Lien de candidature'), AppRoutes.candidature, code),
            ]),
          const SizedBox(height: 16),
        ],
        if (enAttente.isNotEmpty) ...[
          TitreSection(t('À valider ({enAttente})', {'enAttente': nombre})),
          const SizedBox(height: 10),
          for (final u in enAttente) ...[
            _AValider(u, actif: !envoi, statuer: (s) => _statut(u, s)),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
        ] else if (_attenteSeule)
          EtatVide(
              icone: Icons.verified_user_rounded,
              titre: t('Aucun compte à valider')),
      ];

  Widget _ligne(UserModel u, bool gere, String moi) => LigneDonnee(
        avatar: Avatar(u.nomComplet),
        titre: u.nomComplet.isEmpty ? u.email : u.nomComplet,
        detail: [libellesRoles(u.roles), u.email].join('\n'),
        etiquettes: [
          if (u.statut != 'actif') EtiquetteEtat(u.statut),
          if (!u.emailVerifie)
            Etiquette(t('Email non vérifié'), couleur: AppColors.warning),
          if (u.uid == moi) Etiquette(t('Vous'), couleur: context.accentFond),
        ],
        action: u.uid == moi
            ? null
            : PopupMenuButton<String>(
                tooltip: t('Plus d\'actions'),
                enabled: !envoi,
                onSelected: (a) => a == 'roles' ? _modifier(u) : _statut(u, a),
                itemBuilder: (_) => [
                  if (gere && u.roles.any((r) => r != 'etudiant'))
                    PopupMenuItem(
                        value: 'roles', child: Text(t('Modifier les rôles'))),
                  if (u.statut == 'actif')
                    PopupMenuItem(
                        value: 'suspendu', child: Text(t('Suspendre')))
                  else
                    PopupMenuItem(value: 'actif', child: Text(t('Rétablir'))),
                ],
              ),
      );
}

class _LienPublic extends StatelessWidget {
  final String label, route, code;
  const _LienPublic(this.label, this.route, this.code);

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(
              text: '${AppConfig.adressePublique}$route?code=$code'));
          if (context.mounted) afficherMessage(context, t('Lien copié'));
        },
        icon: const Icon(Icons.link_rounded, size: 18),
        label: Text(label),
      );
}

class _AValider extends StatelessWidget {
  final UserModel u;
  final bool actif;
  final void Function(String) statuer;
  const _AValider(this.u, {required this.actif, required this.statuer});

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.all(14),
        rayon: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Avatar(u.nomComplet),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u.nomComplet.isEmpty ? t('Sans nom') : u.nomComplet,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: context.textPrimaryColor)),
                    Text(
                        [
                          libellesRoles(u.roles),
                          if (u.filiere.isNotEmpty) '${u.filiere} ${u.niveau}',
                          u.email,
                        ].join(' · '),
                        style: TextStyle(
                            fontSize: 12.5, color: context.textSecondaryColor)),
                  ],
                ),
              ),
            ]),
            if (!u.emailVerifie) ...[
              const SizedBox(height: 10),
              BandeauInfo(
                t('Cette adresse n\'a pas été confirmée : vérifiez l\'identité autrement.'),
                icone: Icons.mark_email_unread_outlined,
                couleur: AppColors.warning,
              ),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                  onPressed: actif ? () => statuer('actif') : null,
                  child: Text(t('Valider'))),
              OutlinedButton(
                  onPressed: actif ? () => statuer('refuse') : null,
                  child: Text(t('Refuser'))),
            ]),
          ],
        ),
      );
}
