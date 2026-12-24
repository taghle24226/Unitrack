# UniTrack

Application de suivi universitaire (Flutter + Firebase) pour **Android, iOS et le web**.
Les versions bureau (macOS, Windows, Linux) ont été retirées.

| Rôle | Ce qu'il peut faire |
|---|---|
| **Étudiant** | Matières et cours, devoirs et rendus, notes, absences, emploi du temps, discussions, objectifs et simulation, bulletin PDF, recherche dans les cours, assistant de révision |
| **Enseignant** | Publier cours et devoirs, corriger les rendus, saisir notes et absences, consulter son planning, chercher dans ses cours |
| **Scolarité** | Valider les comptes, gérer modules, crédits et matières, régler le barème, publier emplois du temps (conflits signalés) et résultats (versionnés), consulter les statistiques |

## Démarrer sans toucher à la production

Prérequis : Flutter 3.50, Node 22, Java 21, Android Studio et/ou Xcode, un navigateur pour le web.

```bash
flutter pub get
```

```bash
cd firebase_tests && npm ci && npm run emulateurs
```

Dans un deuxième terminal, chargez la promotion fictive :

```bash
cd firebase_tests && npm run demo
```

Puis lancez l'application sur les émulateurs Firebase :

```bash
flutter run --dart-define=USE_FIREBASE_EMULATORS=true
```

Version web, dans le navigateur (détails dans [WEB_SETUP](docs/WEB_SETUP.md)) :

```bash
flutter run -d web-server --web-hostname localhost --web-port 5050 --dart-define=USE_FIREBASE_EMULATORS=true
```

Comptes fictifs, mot de passe `demo1234` : `etudiant@unitrack.test`, `enseignant@unitrack.test`,
`scolarite@unitrack.test`, `attente@unitrack.test` (enseignant non validé).
Sans l'option `USE_FIREBASE_EMULATORS`, l'application vise le vrai projet Firebase. L'option est ignorée en Release.

## Fonctions facultatives

- **Rappels d'échéance** sur téléphone, 24 h et 2 h avant. Ils s'annulent au rendu, à la déconnexion ou si l'échéance change.
- **Recherche par le sens** : modèle e5 téléchargé à la demande (123 Mo), supprimable, exécuté sur l'appareil.
- **Rédaction par Qwen3** : expérimentale, désactivée, réservée au développement local.

Sans modèle, la recherche et l'assistant fonctionnent. Chiffres, licences et limites : [IA](docs/IA.md).

## Avant la mise en service

1. **Déployer les règles de sécurité.** Elles sont dans le dépôt mais ne s'appliquent qu'après la commande ci-dessous.
   Les déployer **avant** la nouvelle application, voir [MIGRATION](docs/MIGRATION.md) :
   ```bash
   firebase deploy --only firestore:rules,storage
   ```
2. **Créer le premier compte scolarité** : s'inscrire dans l'application, puis passer `compteValide` à `true`
   dans `utilisateurs/{uid}` depuis la console Firebase. Ce compte validera ensuite les autres.
3. **Relire les anciens comptes enseignant et scolarité** : ceux créés avant ce champ sont considérés comme valides.
4. **Pour le web** : déclarer l'application web dans Firebase, puis compiler et héberger (voir [WEB_SETUP](docs/WEB_SETUP.md)).

## Vérifier

```bash
flutter analyze --no-fatal-infos
```

```bash
flutter test
```

```bash
cd firebase_tests && npm test
```

## Organisation

```
lib/core/        configuration, routeur, thème, composants partagés
lib/models/      modèles, lecture tolérante de Firestore
lib/services/    accès Firebase, calculs, PDF
lib/features/    écrans, par rôle
firebase_tests/  tests des règles et données fictives
integration_test/ parcours complet, rappels, modèle et fluidité sur appareil
tool/ia/         téléchargement vérifié et évaluation des modèles
```

Documentation : [audit](docs/AUDIT_INITIAL.md) · [corrections](docs/BUGS_FIXED.md) · [iOS](docs/IOS_SETUP.md) ·
[Android](docs/ANDROID_SETUP.md) · [web](docs/WEB_SETUP.md) · [parité](docs/ANDROID_IOS_PARITY.md) · [tests](docs/TEST_REPORT.md) ·
[matrice QA](docs/QA_MATRIX.md) · [migration](docs/MIGRATION.md) · [IA](docs/IA.md) · [captures avant/après](docs/captures/README.md) ·
[bilan](docs/FINAL_REPORT.md)

Les bulletins PDF utilisent Roboto (Apache 2.0) et Noto Sans Arabic (OFL 1.1), dans `assets/fonts`.
