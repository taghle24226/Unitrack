import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/langue.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../services/backend.dart';

/// Même version que `pubspec.yaml` ; un test compare les deux.
const versionApplication = '1.0.0';

String libelleParcours(String p) => switch (p) {
      'connexion' => t('Connexion et accès'),
      'opportunites' => t('Opportunités et recrutement'),
      'messages' => t('Messages'),
      'cv' => t('CV'),
      'agenda' => t('Agenda et horaires'),
      'cours' => t('Cours, devoirs et notes'),
      _ => t('Autre'),
    };

/// Demande d'aide. Le diagnostic est montré en entier et ne part qu'avec un
/// accord : version, système et page, jamais un nom ni un contenu.
Future<void> demanderAide(BuildContext context) async {
  final systeme = kIsWeb ? 'web' : defaultTargetPlatform.name;
  // Page du dessus, identifiants masqués : ce qui est montré est ce qui part.
  final ecran = (GoRouter.maybeOf(context)
              ?.routerDelegate
              .currentConfiguration
              .last
              .matchedLocation ??
          '')
      .replaceAll(RegExp(r'[A-Za-z0-9_-]{16,}'), '…');
  final cle =
      nouvelleReference().substring(3) + nouvelleReference().substring(3);
  await ouvrirFormulaire(
    context,
    titre: t('Signaler un problème'),
    champs: (_) => [
      ChampChoix('parcours', t('Où est le problème ?'), options: [
        for (final p in [
          'connexion', 'cours', 'messages', 'agenda', 'opportunites', 'cv', //
          'autre',
        ])
          (p, libelleParcours(p)),
      ]),
      ChampTexte('message', t('Que s\'est-il passé ?'),
          lignes: 4,
          max: 1000,
          aide: t(
              'N\'écrivez ni mot de passe, ni information sur une autre personne.')),
      ChampLibre('reference', t('Référence de l\'erreur'),
          requis: false,
          initiale: RefusBackend.derniere,
          aide:
              t('Elle commence par UT-. Laissez vide si vous n\'en avez pas.'),
          verifier: (v) {
            final r = '${v ?? ''}'.trim();
            return r.isEmpty || formeReference.stringMatch(r) == r
                ? null
                : t('Cette référence est incomplète.');
          },
          dessiner: (valeur, changer) => TextFormField(
                initialValue: '${valeur ?? ''}',
                enabled: changer != null,
                maxLength: 11,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                    labelText: t('Référence de l\'erreur'), counterText: ''),
                onChanged: changer,
              )),
      ChampOui('consentement', t('Joindre les informations techniques'),
          initiale: false),
    ],
    apercu: (context, v) => v['consentement'] != true
        ? const SizedBox.shrink()
        : CarteInfos(titre: t('Informations jointes'), lignes: [
            (t('Version'), versionApplication),
            (t('Système'), systeme),
            (t('Page'), ecran),
          ]),
    bouton: t('Envoyer'),
    action: 'aide.demander',
    donnees: (v) => {
      'cle': cle,
      'parcours': v['parcours'],
      'message': v['message'],
      'reference': '${v['reference'] ?? ''}'.trim(),
      'consentement': v['consentement'],
      if (v['consentement'] == true) ...{
        'version': versionApplication,
        'plateforme': systeme,
        'ecran': ecran,
      },
    },
    succes: t('Demande envoyée. La réponse arrivera dans vos notifications.'),
  );
}
