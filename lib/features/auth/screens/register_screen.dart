import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';
import '../../../services/auth_service.dart';
import '../providers/session_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _prenomCtrl = TextEditingController();
  final _nomCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  UserRole _role = UserRole.etudiant;
  String _niveau = Promo.niveaux.first;
  String _filiere = Promo.filieresLicence.first;
  bool _loading = false;
  String? _error;

  Future<void> _register() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final etudiant = _role == UserRole.etudiant;
    try {
      // Le routeur ouvre l'espace de l'utilisateur dès que son profil existe.
      await ref.read(authServiceProvider).register(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
            nom: _nomCtrl.text.trim(),
            prenom: _prenomCtrl.text.trim(),
            role: _role,
            filiere: etudiant ? _filiere : '',
            niveau: etudiant ? _niveau : '',
          );
    } catch (e) {
      if (mounted) setState(() => _error = messageErreur(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: const AppBackButton(accueil: AppRoutes.login),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _champs(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _champs(BuildContext context) => [
        Text(t('Créer un compte'),
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: context.textPrimaryColor)),
        const SizedBox(height: 4),
        Text(t('Remplissez vos informations pour commencer'),
            style: TextStyle(fontSize: 14, color: context.textSecondaryColor)),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _prenomCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.givenName],
                decoration: InputDecoration(labelText: t('Prénom')),
                validator: Valider.requis,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _nomCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.familyName],
                decoration: InputDecoration(labelText: t('Nom')),
                validator: Valider.requis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ChampEmail(controller: _emailCtrl),
        const SizedBox(height: 16),
        ChampMotDePasse(
            controller: _passwordCtrl,
            autofill: const [AutofillHints.newPassword]),
        const SizedBox(height: 16),
        ChampMotDePasse(
          controller: _confirmCtrl,
          label: t('Confirmer le mot de passe'),
          autofill: const [AutofillHints.newPassword],
          onSubmitted: (_) => _register(),
          validator: (v) => v != _passwordCtrl.text
              ? t('Les mots de passe ne correspondent pas')
              : null,
        ),
        const SizedBox(height: 20),
        Text(t('Rôle'),
            style: TextStyle(fontSize: 13, color: context.textSecondaryColor)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (role, label, icone, couleur) in [
              (
                UserRole.etudiant,
                t('Étudiant'),
                Icons.school_outlined,
                AppColors.primary
              ),
              (
                UserRole.enseignant,
                t('Enseignant'),
                Icons.person_outlined,
                AppColors.success
              ),
              (
                UserRole.scolarite,
                t('Scolarité'),
                Icons.admin_panel_settings_outlined,
                AppColors.purple
              ),
            ]) ...[
              if (role != UserRole.etudiant) const SizedBox(width: 8),
              Expanded(
                child: _RoleChip(
                  label: label,
                  icon: icone,
                  color: couleur,
                  selected: _role == role,
                  onTap: () => setState(() => _role = role),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        if (_role == UserRole.etudiant)
          ChoixPromo(
            niveau: _niveau,
            filiere: _filiere,
            onChange: (n, f) => setState(() {
              _niveau = n;
              _filiere = f;
            }),
          )
        else
          BandeauInfo(
            t('Ce compte devra être validé par la scolarité avant de donner accès à l\'application.'),
            icone: Icons.verified_user_outlined,
          ),
        const SizedBox(height: 20),
        if (_error != null) ...[
          BandeauErreur(_error!),
          const SizedBox(height: 16),
        ],
        GradientButton(
            label: t('Créer mon compte'),
            chargement: _loading,
            onPressed: _register),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: () => context.retour(AppRoutes.login),
            child: Text.rich(
              TextSpan(
                text: t('Déjà un compte ? '),
                style: TextStyle(color: context.textSecondaryColor),
                children: [
                  TextSpan(
                    text: t('Se connecter'),
                    style: TextStyle(
                        color: context.encre(AppColors.primary),
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];

  @override
  void dispose() {
    _prenomCtrl.dispose();
    _nomCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }
}

class _RoleChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _RoleChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? color.withAlpha(30) : context.surfaceColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? color : context.borderColor,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              children: [
                Icon(icon,
                    color:
                        selected ? context.encre(color) : context.textHintColor,
                    size: 20),
                const SizedBox(height: 4),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.normal,
                      color: selected
                          ? context.encre(color)
                          : context.textSecondaryColor,
                    )),
              ],
            ),
          ),
        ),
      );
}
