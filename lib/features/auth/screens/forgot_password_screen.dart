import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../services/auth_service.dart';
import '../providers/session_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  bool _sent = false;
  String? _error;

  Future<void> _sendReset() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).resetPassword(_emailCtrl.text.trim());
      if (mounted) setState(() => _sent = true);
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
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: _sent ? _buildSuccess() : _buildForm(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() => Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(context.isDark ? 50 : 25),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.lock_reset_rounded,
                  color: AppColors.primary, size: 32),
            ),
            const SizedBox(height: 20),
            Text(t('Mot de passe oublié ?'),
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: context.textPrimaryColor)),
            const SizedBox(height: 8),
            Text(
              t('Entrez votre adresse email et nous vous enverrons un lien pour réinitialiser votre mot de passe.'),
              style: TextStyle(
                  fontSize: 14, color: context.textSecondaryColor, height: 1.5),
            ),
            const SizedBox(height: 28),
            ChampEmail(controller: _emailCtrl),
            const SizedBox(height: 16),
            if (_error != null) ...[
              BandeauErreur(_error!),
              const SizedBox(height: 16),
            ],
            GradientButton(
                label: t('Envoyer le lien'),
                chargement: _loading,
                onPressed: _sendReset),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: () => context.retour(AppRoutes.login),
                child: Text(t('Retour à la connexion')),
              ),
            ),
          ],
        ),
      );

  Widget _buildSuccess() => Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.success.withAlpha(context.isDark ? 50 : 30),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.mark_email_read_outlined,
                color: AppColors.success, size: 44),
          ),
          const SizedBox(height: 24),
          Text(t('Vérifiez vos emails'),
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimaryColor)),
          const SizedBox(height: 12),
          Text(
            t('Si un compte existe pour {trim}, un lien de réinitialisation vient d\'être envoyé.\nPensez à vérifier vos spams.',
                {'trim': _emailCtrl.text.trim()}),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 14, color: context.textSecondaryColor, height: 1.6),
          ),
          const SizedBox(height: 32),
          GradientButton(
              label: t('Retour à la connexion'),
              onPressed: () => context.retour(AppRoutes.login)),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(() => _sent = false),
            child: Text(t('Renvoyer le lien')),
          ),
        ],
      );

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }
}
