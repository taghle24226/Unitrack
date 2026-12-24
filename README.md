# UniTrack

Plateforme de gestion universitaire pour plusieurs établissements indépendants : **Android, iOS et web** (Flutter + Firebase).

Chaque établissement a son espace, ses équipes, ses données et son contrat. **Seuls les établissements paient UniTrack** : rien n'est
demandé aux étudiants ni aux enseignants, sans publicité ni commission.

| Espace | Ce qu'on y fait |
|---|---|
| **Console du propriétaire** (`/platform`) | Clients, offres, devis, contrats, factures, virements à vérifier, assistance, équipe, journal |
| **Administration** | Réglages, logo, équipe, campus, candidatures, inscriptions, import, classes, documents, abonnement, export |
| **Scolarité** | Accès à valider, modules et crédits, barème, plannings, examens et rattrapages, charge des enseignants, résultats versionnés, procès-verbal, réclamations |
| **Finances** (facultatif) | Frais de scolarité de l'établissement, bourses, encaissements, clôtures |
| **Enseignant** | Classes, cours, devoirs, QCM, corrections, notes, appel, planning |
| **Étudiant** | Aujourd'hui, classes, travaux, notes, planning, examens, bulletin, démarches, recherche dans les cours |

> **État** : tout fonctionne sur émulateurs, avec deux universités fictives. **Rien n'est déployé.** Aucun prestataire de paiement ni
> service d'email réel n'est branché. Détail et suite : [AVANCEMENT](docs/AVANCEMENT.md).

![Console du propriétaire](docs/captures/plateforme/console_vue_generale.jpg)

## Démarrer sans toucher à la production

Prérequis : Flutter 3.50, Node 22, Java 21, un navigateur, et Android Studio ou Xcode pour les téléphones.

```bash
flutter pub get
```

```bash
npm --prefix functions ci && npm --prefix firebase_tests ci
```

Émulateurs, à laisser ouverts :

```bash
npm --prefix firebase_tests run emulateurs
```

Dans un deuxième terminal, les deux universités fictives, puis l'application :

```bash
npm --prefix firebase_tests run demo
```

```bash
flutter run -d web-server --web-hostname localhost --web-port 5050 --dart-define=USE_FIREBASE_EMULATORS=true
```

Ouvrez **http://localhost:5050**, ou **http://localhost:5050/platform** pour la console. Comptes et visite guidée :
[DEMO](docs/DEMO.md).

Sans l'option `USE_FIREBASE_EMULATORS`, l'application vise le vrai projet Firebase. L'option est ignorée en Release.

## Fonctions facultatives

- **Rappels d'échéance** sur téléphone, 24 h et 2 h avant. Ils s'annulent au rendu, à la déconnexion ou si l'échéance change.
- **Recherche par le sens** : modèle e5 téléchargé à la demande (123 Mo), supprimable, exécuté sur l'appareil.
- **Rédaction par Qwen3** : expérimentale, désactivée, réservée au développement local.

Sans modèle, la recherche et l'assistant fonctionnent. Chiffres, licences et limites : [IA](docs/IA.md).

## Avant la mise en service

Rien n'est automatique, et chaque étape demande votre décision. Dans l'ordre :

1. Forfait Blaze et Identity Platform (SMS) sur le projet Firebase.
2. Sauvegarde, puis déploiement des règles, des index et des fonctions.
3. Accès propriétaire par commande, simulée par défaut : [SUPERADMIN_SETUP](docs/SUPERADMIN_SETUP.md).
4. Anciennes données : [MIGRATION](docs/MIGRATION.md).
5. Application web déclarée et hébergée : [WEB_SETUP](docs/WEB_SETUP.md).
6. Avant le premier contrat payant : liste dans [AVANCEMENT](docs/AVANCEMENT.md).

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
lib/features/    écrans, par espace
functions/       backend TypeScript : contrats, factures, rôles, inscriptions, classes
firebase_tests/  tests des règles et du backend, données fictives
integration_test/ parcours complet, rappels, modèle et fluidité sur appareil
tool/ia/         téléchargement vérifié et évaluation des modèles
```

Documentation : [architecture](docs/ARCHITECTURE.md) · [rôles](docs/ROLES.md) · [facturation](docs/BILLING.md) ·
[console](docs/SUPERADMIN_SETUP.md) · [démonstration](docs/DEMO.md) · [migration](docs/MIGRATION.md) ·
[avancement](docs/AVANCEMENT.md) · [matrice QA](docs/QA_MATRIX.md) · [tests](docs/TEST_REPORT.md) · [IA](docs/IA.md) ·
[iOS](docs/IOS_SETUP.md) · [Android](docs/ANDROID_SETUP.md) · [web](docs/WEB_SETUP.md) ·
[parité](docs/ANDROID_IOS_PARITY.md) · [captures](docs/captures/README.md)

Historique : [audit](docs/AUDIT_INITIAL.md) · [corrections](docs/BUGS_FIXED.md) · [bilan précédent](docs/FINAL_REPORT.md)

Les bulletins PDF utilisent Roboto (Apache 2.0) et Noto Sans Arabic (OFL 1.1), dans `assets/fonts`.
