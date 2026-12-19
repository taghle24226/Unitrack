import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';

class UtilisateursScreen extends ConsumerStatefulWidget {
  const UtilisateursScreen({super.key});

  @override
  ConsumerState<UtilisateursScreen> createState() => _UtilisateursScreenState();
}

class _UtilisateursScreenState extends ConsumerState<UtilisateursScreen>
    with SoumissionMixin {
  UserRole _role = UserRole.etudiant;
  String _texte = '';

  static String _libelle(UserRole role) => switch (role) {
        UserRole.etudiant => 'Étudiant',
        UserRole.enseignant => 'Enseignant',
        UserRole.scolarite => 'Scolarité',
      };

  Future<void> _valider(UserModel user) async {
    if (!await confirmer(
      context,
      titre: 'Valider ce compte ?',
      message: '${user.nomComplet} (${user.email}) aura accès à l\'espace '
          '${_libelle(user.role)}. Vérifiez son identité.',
      action: 'Valider',
    )) {
      return;
    }
    if (!mounted) return;
    await soumettre(() => ref.read(repositoryProvider).validerCompte(user.uid),
        succes: 'Compte validé');
  }

  @override
  Widget build(BuildContext context) {
    final etudiants = ref.watch(etudiantsProvider);
    final personnel = ref.watch(personnelProvider);
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: barreApp('Utilisateurs', accueil: AppRoutes.dashboardScolarite),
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
                TitreSection('À valider (${enAttente.length})',
                    gradient: AppColors.accentGradient),
                const SizedBox(height: 10),
                for (final u in enAttente)
                  _Personne(
                    u,
                    detail: '${_libelle(u.role)} · ${u.email}',
                    action: FilledButton(
                      onPressed: envoi ? null : () => _valider(u),
                      child: const Text('Valider'),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
              TextField(
                onChanged: (v) => setState(() => _texte = v),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Nom, email ou promotion',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              ChoixPastilles<UserRole>(
                options: const [
                  (UserRole.etudiant, 'Étudiants'),
                  (UserRole.enseignant, 'Enseignants'),
                  (UserRole.scolarite, 'Scolarité'),
                ],
                valeur: _role,
                onChange: (r) => setState(() => _role = r),
              ),
              const SizedBox(height: 10),
              Text('${liste.length} compte${liste.length > 1 ? 's' : ''}',
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondaryColor)),
            ],
          ),
        ),
        if (liste.isEmpty)
          const SliverToBoxAdapter(
            child: EtatVide(
                icone: Icons.person_search_rounded,
                titre: 'Aucun compte trouvé'),
          ),
        SliverPadding(
          padding: margesPage(context, haut: 0),
          sliver: SliverList.builder(
            itemCount: liste.length,
            itemBuilder: (_, i) => _Personne(
              liste[i],
              detail: liste[i].email,
              action: liste[i].role == UserRole.etudiant
                  ? Etiquette(Promo.de(liste[i])?.label ?? 'Sans promotion',
                      couleur: AppColors.primary)
                  : null,
            ),
          ),
        ),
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
                  Text(user.nomComplet.isEmpty ? 'Sans nom' : user.nomComplet,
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
