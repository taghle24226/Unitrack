import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../services/auth_service.dart';
import '../providers/session_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  String? _error;

  /// Le routeur ouvre l'espace de l'utilisateur dès que son profil est chargé.
  Future<void> _connecter(Future<void> Function(AuthService) operation) async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await operation(ref.read(authServiceProvider));
    } catch (e) {
      if (mounted) setState(() => _error = messageErreur(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _login() {
    if (!_formKey.currentState!.validate()) return;
    _connecter((a) => a.login(_emailCtrl.text.trim(), _passwordCtrl.text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: Stack(
        children: [
          const Positioned(
              top: -60, right: -60, child: _Halo(200, AppColors.primary)),
          const Positioned(
              bottom: -80, left: -40, child: _Halo(250, AppColors.secondary)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: AutofillGroup(
                    child: Form(key: _formKey, child: _formulaire(context)),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 8,
            child: SafeArea(
              child: IconButton(
                tooltip: 'Paramètres',
                icon: Icon(Icons.settings_outlined,
                    color: context.textSecondaryColor),
                onPressed: () => context.ouvrir(AppRoutes.settings),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formulaire(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: LogoUniTrack()),
          const SizedBox(height: 40),
          Text('Connexion',
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor,
                  letterSpacing: -0.5)),
          const SizedBox(height: 4),
          Text('Entrez vos identifiants pour continuer',
              style:
                  TextStyle(fontSize: 14, color: context.textSecondaryColor)),
          const SizedBox(height: 24),
          ChampEmail(controller: _emailCtrl),
          const SizedBox(height: 14),
          ChampMotDePasse(
              controller: _passwordCtrl, onSubmitted: (_) => _login()),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.ouvrir(AppRoutes.forgotPassword),
              child: const Text('Mot de passe oublié ?',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            BandeauErreur(_error!),
          ],
          const SizedBox(height: 20),
          GradientButton(
              label: 'Se connecter', chargement: _loading, onPressed: _login),
          if (AppConfig.connexionGoogle) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('ou',
                      style: TextStyle(
                          color: context.textHintColor, fontSize: 13)),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _loading
                    ? null
                    : () => _connecter((a) => a.signInWithGoogle()),
                icon: Icon(Icons.g_mobiledata,
                    size: 24, color: context.textPrimaryColor),
                label: Text('Continuer avec Google',
                    style: TextStyle(
                        color: context.textPrimaryColor,
                        fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: context.borderColor),
                  backgroundColor: context.surfaceColor,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Center(
            child: TextButton(
              onPressed: () => context.ouvrir(AppRoutes.register),
              child: Text.rich(
                TextSpan(
                  text: 'Pas encore de compte ? ',
                  style: TextStyle(
                      color: context.textSecondaryColor, fontSize: 14),
                  children: [
                    TextSpan(
                      text: 'Créer un compte',
                      style: TextStyle(
                          color: context.encre(AppColors.primary),
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }
}

class _Halo extends StatelessWidget {
  final double taille;
  final Color couleur;
  const _Halo(this.taille, this.couleur);

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: taille,
          height: taille,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
                colors: [couleur.withAlpha(30), couleur.withAlpha(0)]),
          ),
        ),
      );
}

class LogoUniTrack extends StatelessWidget {
  const LogoUniTrack({super.key});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withAlpha(70),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child:
                const Icon(Icons.school_rounded, color: Colors.white, size: 42),
          ),
          const SizedBox(height: 18),
          Text('UniTrack',
              style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor,
                  letterSpacing: -1)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text('Smart Student Manager',
                style: TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3)),
          ),
        ],
      );
}
