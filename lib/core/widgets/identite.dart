import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../services/auth_service.dart';
import '../../services/backend.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../providers/firebase_providers.dart';
import 'formulaire.dart';
import 'ui.dart';

/// Code du second facteur, `null` si la personne abandonne.
Future<String?> demanderCode(BuildContext context, String indice) =>
    showDialog<String>(
        context: context, builder: (_) => _DialogueCode(indice: indice));

class _DialogueCode extends StatefulWidget {
  final String indice;
  const _DialogueCode({required this.indice});

  @override
  State<_DialogueCode> createState() => _DialogueCodeState();
}

class _DialogueCodeState extends State<_DialogueCode> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _valider() {
    if (_code.text.trim().length == 6) Navigator.pop(context, _code.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(t('Double authentification')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.indice.isEmpty
                ? t('Entrez le code à 6 chiffres.')
                : t('Entrez le code à 6 chiffres ({indice}).',
                    {'indice': valeurLtr(widget.indice)})),
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              autofillHints: const [AutofillHints.oneTimeCode],
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: t('Code')),
              onSubmitted: (_) => _valider(),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Annuler'))),
          FilledButton(onPressed: _valider, child: Text(t('Confirmer'))),
        ],
      );
}

/// Redemande le mot de passe. Vrai si l'identité est confirmée.
Future<bool> confirmerIdentite(BuildContext context) async =>
    await showDialog<bool>(
        context: context, builder: (_) => const _DialogueMotDePasse()) ??
    false;

class _DialogueMotDePasse extends ConsumerStatefulWidget {
  const _DialogueMotDePasse();

  @override
  ConsumerState<_DialogueMotDePasse> createState() =>
      _DialogueMotDePasseState();
}

class _DialogueMotDePasseState extends ConsumerState<_DialogueMotDePasse> {
  final _motDePasse = TextEditingController();
  bool _envoi = false;
  String? _erreur;

  @override
  void dispose() {
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (_envoi || _motDePasse.text.isEmpty) return;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref.read(authServiceProvider).reauthentifier(_motDePasse.text,
          demanderCode: (i) async => mounted ? demanderCode(context, i) : null);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = messageErreur(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(t('Confirmez votre identité')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t(
                  'Cette opération est sensible. Entrez votre mot de passe pour continuer.')),
              const SizedBox(height: 16),
              ChampMotDePasse(
                  controller: _motDePasse, onSubmitted: (_) => _valider()),
              if (_erreur != null) ...[
                const SizedBox(height: 12),
                BandeauErreur(_erreur!),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: _envoi ? null : () => Navigator.pop(context, false),
              child: Text(t('Annuler'))),
          FilledButton(
              onPressed: _envoi ? null : _valider, child: Text(t('Confirmer'))),
        ],
      );
}

/// Appelle le serveur au nom de l'établissement ouvert. S'il exige une connexion récente, redemande le mot de
/// passe puis recommence, une seule fois.
Future<Map<String, dynamic>> appelerServeur(
    BuildContext context, WidgetRef ref, String action,
    [Map<String, Object?> saisie = const {}]) async {
  final etablissement = ref.read(institutionIdProvider);
  final donnees = {
    // La console et les pages publiques désignent elles-mêmes leur cible.
    if (etablissement.isNotEmpty &&
        !action.startsWith('plateforme.') &&
        !action.startsWith('public.'))
      'institutionId': etablissement,
    ...saisie,
  };
  final backend = ref.read(backendProvider);
  try {
    return await backend.appeler(action, donnees);
  } on RefusBackend catch (e) {
    if (e.cle != 'reconnexion' || !context.mounted) rethrow;
    if (!await confirmerIdentite(context)) {
      throw AuthErreur(t('Opération annulée.'));
    }
    return backend.appeler(action, donnees);
  }
}
