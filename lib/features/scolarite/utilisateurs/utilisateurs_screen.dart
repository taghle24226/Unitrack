import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';

class UtilisateursScreen extends ConsumerStatefulWidget {
  /// N'affiche que les comptes à valider.
  final bool enAttente;
  const UtilisateursScreen({super.key, this.enAttente = false});

  @override
  ConsumerState<UtilisateursScreen> createState() => _UtilisateursScreenState();
}

class _UtilisateursScreenState extends ConsumerState<UtilisateursScreen>
    with SoumissionMixin {
  UserRole _role = UserRole.etudiant;
  late bool _attenteSeule = widget.enAttente;
  String _texte = '';

  static String _libelle(UserRole role) => switch (role) {
        UserRole.etudiant => t('Étudiant'),
        UserRole.enseignant => t('Enseignant'),
        UserRole.scolarite => t('Scolarité'),
      };

  Future<void> _valider(UserModel user) async {
    if (!await confirmer(
      context,
      titre: t('Valider ce compte ?'),
      message: t(
          '{nomComplet} ({email}) aura accès à l\'espace {role}. Vérifiez son identité.',
          {
            'nomComplet': user.nomComplet,
            'email': user.email,
            'role': _libelle(user.role)
          }),
      action: t('Valider'),
    )) {
      return;
    }
    if (!mounted) return;
    await soumettre(() => ref.read(repositoryProvider).validerCompte(user.uid),
        succes: t('Compte validé'));
  }

  @override
  Widget build(BuildContext context) {
    final etudiants = ref.watch(etudiantsProvider);
    final personnel = ref.watch(personnelProvider);
    return Scaffold(
      appBar:
          barreApp(t('Utilisateurs'), accueil: AppRoutes.dashboardScolarite),
      body: VueAsync(
        valeur: combiner([etudiants, personnel],
            () => [...etudiants.requireValue, ...personnel.requireValue]),
        reessayer: () {
          ref.invalidate(etudiantsProvider);
          ref.invalidate(personnelProvider);
        },
        contenu: _page,
      ),
    );
  }

  Widget _page(List<UserModel> tous) {
    final enAttente = tous.where((u) => !u.compteValide).toList();
    final cherche = _texte.trim().toLowerCase();
    final liste = [
      for (final u in tous)
        if (u.compteValide &&
            u.role == _role &&
            '${u.prenom} ${u.nom} ${u.email} ${u.filiere} ${u.niveau}'
                .toLowerCase()
                .contains(cherche))
          u,
    ];
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: margesPage(context).copyWith(bottom: 12),
          sliver: SliverList.list(
            children: [
              if (enAttente.isNotEmpty) ...[
                TitreSection(t('À valider ({enAttente})',
                    {'enAttente': enAttente.length})),
                const SizedBox(height: 10),
                for (final u in enAttente)
                  _Personne(
                    u,
                    detail: '${_libelle(u.role)} · ${u.email}',
                    action: FilledButton(
                      onPressed: envoi ? null : () => _valider(u),
                      child: Text(t('Valider')),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
              if (_attenteSeule) ...[
                if (enAttente.isEmpty)
                  EtatVide(
                      icone: Icons.verified_user_rounded,
                      titre: t('Aucun compte à valider')),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _attenteSeule = false),
                    child: Text(t('Voir tous les comptes')),
                  ),
                ),
              ],
              if (!_attenteSeule) ...[
                TextField(
                  onChanged: (v) => setState(() => _texte = v),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: t('Nom, email ou promotion'),
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                ChoixPastilles<UserRole>(
                  options: [
                    (UserRole.etudiant, t('Étudiants')),
                    (UserRole.enseignant, t('Enseignants')),
                    (UserRole.scolarite, t('Scolarité')),
                  ],
                  valeur: _role,
                  onChange: (r) => setState(() => _role = r),
                ),
                const SizedBox(height: 10),
                Text(tn(liste.length, '{n} compte', '{n} comptes'),
                    style: TextStyle(
                        fontSize: 12, color: context.textSecondaryColor)),
              ],
            ],
          ),
        ),
        if (!_attenteSeule) ...[
          if (liste.isEmpty)
            SliverToBoxAdapter(
              child: EtatVide(
                  icone: Icons.person_search_rounded,
                  titre: t('Aucun compte trouvé')),
            ),
          SliverPadding(
            padding: margesPage(context, haut: 0),
            sliver: SliverList.builder(
              itemCount: liste.length,
              itemBuilder: (_, i) => _Personne(
                liste[i],
                detail: liste[i].email,
                action: liste[i].role == UserRole.etudiant
                    ? Etiquette(
                        Promo.de(liste[i])?.label ?? t('Sans promotion'),
                        couleur: context.accentFond)
                    : null,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Personne extends StatelessWidget {
  final UserModel user;
  final String detail;
  final Widget? action;
  const _Personne(this.user, {required this.detail, this.action});

  @override
  Widget build(BuildContext context) => Carte(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Avatar(user.nomComplet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      user.nomComplet.isEmpty ? t('Sans nom') : user.nomComplet,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: context.textPrimaryColor)),
                  Text(detail,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, color: context.textSecondaryColor)),
                ],
              ),
            ),
            if (action != null) ...[const SizedBox(width: 8), action!],
          ],
        ),
      );
}
