import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../services/auth_service.dart';
import '../providers/session_provider.dart';

/// Crée une identité, sans aucun rôle : l'accès à un établissement vient d'une
/// invitation ou d'une demande acceptée.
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

  bool _loading = false;
  String? _error;

  Future<void> _register() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Le routeur ouvre la page suivante dès que l'identité existe.
      await ref.read(authServiceProvider).register(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
            nom: _nomCtrl.text.trim(),
            prenom: _prenomCtrl.text.trim(),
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
              child: AutofillGroup(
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
        Text(
            t('Vous rejoindrez ensuite votre établissement avec son code ou une invitation.'),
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
            onPressed: () => context.canPop()
                ? context.retour(AppRoutes.login)
                : context.go(AppRoutes.login),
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
