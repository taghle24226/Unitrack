# Rapport de tests

Exécuté le 19 décembre 2026 sur Mac Apple Silicon, Flutter 3.50.0, Xcode 27.3. Données fictives et émulateurs Firebase locaux ;
aucune donnée de production lue ni modifiée.

## Automatisés

| Suite | Commande | Réussis | Échoués |
|---|---|---|---|
| Unitaires et interface | `flutter test` | 74 | 0 |
| Règles Firestore et Storage | `cd firebase_tests && npm test` | 43 | 0 |
| Parcours complet, iPhone 17e (iOS 27.3) | voir ci-dessous | 1 | 0 |
| Parcours complet, iPhone 18 Pro (iOS 27.3) | voir ci-dessous | 1 | 0 |
| Parcours complet, Android (AVD Medium Phone, API 37) | voir ci-dessous | 1 | 0 |

Soit **120 exécutions, 120 réussies**. Le parcours visite 36 écrans avec les trois rôles, rend puis corrige un devoir, envoie un
fichier, écrit un message hors connexion, puis change de compte.

```bash
CAPTURES=$PWD/docs/captures/ios flutter drive -d <appareil> --driver test_driver/integration_test.dart --target integration_test/parcours_test.dart --dart-define=USE_FIREBASE_EMULATORS=true
```

Les tests d'interface couvrent aussi : écran de 320 pt, texte à 150 %, paysage sombre, tablette, base vide, erreur serveur,
session expirée, double appui, bouton retour, formulaires invalides, cibles tactiles et libellés d'accessibilité.

## À la main

| Vérification | Android | iOS |
|---|---|---|
| Session conservée après relance | ✅ arrêt forcé | ✅ relance de l'application |
| Bulletin PDF et feuille de partage | ✅ | ✅ (PDF relu, accents corrects) |
| Serveur injoignable | ✅ message clair, pas de blocage | ⬜ |
| Retour par glissement | ⬜ | ✅ |
| Démarrage de l'APK Release | ✅ écran de connexion | — |
| Icône et nom | ⬜ | ✅ |

## Builds

| Cible | Résultat |
|---|---|
| Android debug et Release | ✅ |
| iOS simulateur | ✅ |
| iOS appareil arm64, sans signature | ✅ |
| IPA signé | ⛔ aucun certificat Apple |

## Non testé

- Un vrai téléphone, VoiceOver et TalkBack à la main, la fenêtre système de choix de fichier.
- La connexion au vrai projet Firebase, volontairement évitée, et l'envoi réel d'un email de réinitialisation.
- Les performances : aucun chiffre n'est annoncé faute de mesure.

## Incidents rencontrés

- Le premier parcours iOS affichait « All tests passed » sans avoir rien exécuté. Le pilote échoue désormais si le parcours ne va
  pas jusqu'au bout.
- Le parcours a révélé une barre d'état illisible sur Android et un badge illisible en mode sombre : corrigés.

Captures : [iOS](captures/ios) · [Android](captures/android).
