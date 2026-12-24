# Configurer iOS

Version minimale iOS 16 (imposée par ONNX Runtime, utilisé par la recherche par le sens) · identifiant `com.sup.uniTrack` · nom affiché « UniTrack ».

## Simulateur

```bash
open -a Simulator
```

```bash
flutter run --dart-define=USE_FIREBASE_EMULATORS=true
```

L'application compilée se trouve dans `build/ios/iphonesimulator/Runner.app`.

## Installer sur un vrai iPhone

Aucun certificat Apple n'est installé sur le Mac de développement : il n'existe donc pas d'IPA signé.

1. Xcode → Réglages (⌘,) → Accounts → **+** → votre identifiant Apple.
2. Ouvrir `ios/Runner.xcworkspace`.
3. Cible **Runner** → Signing & Capabilities → cocher *Automatically manage signing* et choisir votre équipe.
4. Sur l'iPhone : Réglages → Confidentialité et sécurité → **Mode développeur**.
5. Brancher l'iPhone puis appuyer sur ⌘R.

Un compte gratuit suffit pour un essai de 7 jours. TestFlight et l'App Store demandent l'Apple Developer Program.

## Firebase

`GoogleService-Info.plist` est déclaré pour `com.example.uniTrack`, alors que l'application s'appelle `com.sup.uniTrack`.
L'authentification par email fonctionne, mais il faut enregistrer une application iOS `com.sup.uniTrack` dans la console
Firebase puis lancer `flutterfire configure` avant la mise en service.

## Connexion Google (masquée)

1. Activer Google dans Firebase Authentication et télécharger la nouvelle configuration.
2. Ajouter `GIDClientID` et le schéma d'URL `REVERSED_CLIENT_ID` dans `ios/Runner/Info.plist`.
3. Compiler avec `--dart-define=GOOGLE_SIGN_IN=true`.

Apple impose de proposer aussi « Se connecter avec Apple » si une connexion Google est offerte.

## Choix techniques

- Les jetons de session sont gardés dans le trousseau par Firebase Auth ; l'application ne stocke aucun mot de passe.
- Les fichiers passent par le sélecteur système : aucune permission n'est demandée au démarrage.
- Trois choses distinctes : les notifications dans l'application, calculées depuis les données ; les rappels d'échéance, programmés
  sur l'appareil et facultatifs ; l'envoi à distance (push), qui n'existe pas.
