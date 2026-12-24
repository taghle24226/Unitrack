import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/marque.dart';
import '../../../core/widgets/ui.dart';
import '../../../services/auth_service.dart';
import '../providers/session_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  /// Page à ouvrir une fois connecté.
  final String? suite;
  const LoginScreen({super.key, this.suite});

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
    _connecter((a) => a.login(_emailCtrl.text.trim(), _passwordCtrl.text,
        demanderCode: (i) async => mounted ? demanderCode(context, i) : null));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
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
          PositionedDirectional(
            top: 0,
            end: 8,
            child: SafeArea(
              child: IconButton(
                tooltip: t('Paramètres'),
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
          Text(t('Connexion'),
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor,
                  letterSpacing: -0.5)),
          const SizedBox(height: 4),
          Text(t('Entrez vos identifiants pour continuer'),
              style:
                  TextStyle(fontSize: 14, color: context.textSecondaryColor)),
          const SizedBox(height: 24),
          ChampEmail(controller: _emailCtrl),
          const SizedBox(height: 14),
          ChampMotDePasse(
              controller: _passwordCtrl, onSubmitted: (_) => _login()),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => context.ouvrir(AppRoutes.forgotPassword),
              child: Text(t('Mot de passe oublié ?'),
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            BandeauErreur(_error!),
          ],
          const SizedBox(height: 20),
          GradientButton(
              label: t('Se connecter'),
              chargement: _loading,
              onPressed: _login),
          if (AppConfig.connexionGoogle) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(t('ou'),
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
                label: Text(t('Continuer avec Google'),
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
              // La page demandée avant la connexion suit la création du compte.
              onPressed: () => context.ouvrir(widget.suite == null
                  ? AppRoutes.register
                  : Uri(
                      path: AppRoutes.register,
                      queryParameters: {'suite': widget.suite}).toString()),
              child: Text.rich(
                TextSpan(
                  text: t('Pas encore de compte ? '),
                  style: TextStyle(
                      color: context.textSecondaryColor, fontSize: 14),
                  children: [
                    TextSpan(
                      text: t('Créer un compte'),
                      style: TextStyle(
                          color: context.accent, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: () => context.ouvrir(AppRoutes.offres),
                  child: Text(t('Vous dirigez un établissement ?')),
                ),
                TextButton(
                  onPressed: () => context.ouvrir(AppRoutes.verifier),
                  child: Text(t('Vérifier un document')),
                ),
              ],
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
