# Rapport de tests

## 24 décembre 2026 — plateforme à plusieurs établissements

Mac Apple Silicon M5 16 Go, Flutter 3.50.0, Xcode 27.3, Node 22. Émulateurs Firebase locaux, deux universités fictives.
Détail par parcours : [QA_MATRIX.md](QA_MATRIX.md).

| Suite | Commande | Réussis | Échoués |
|---|---|---|---|
| Application : calculs, écrans, langues, rejets | `flutter test` | 285 (1 ignoré : demande le modèle e5) | 0 |
| Règles Firestore, Storage, migration des notes | `cd firebase_tests && npm run test:regles` | 64 | 0 |
| Plateforme, sur les vraies fonctions | `cd firebase_tests && npm run test:plateforme` | 43 | 0 |
| Migration vers un établissement | même commande | 11 | 0 |
| Parcours complet, Chrome 159 | voir [DEMO](DEMO.md) | 1 | 0 |
| Parcours complet, iPhone 17e (iOS 27.3) | voir [DEMO](DEMO.md) | 1 | 0 |
| Parcours complet, Android (API 37) | voir [DEMO](DEMO.md) | 1 | 0 |

Le parcours enchaîne 85 écrans : mot de passe oublié, console avec second facteur, virement validé, étudiant, classe, enseignant
partagé entre A et B, demande d'accès, scolarité, publication, rectification, examens, direction, caisse, Université B, autre promotion,
correction, bulletin et inscription. Les écritures sont relues sur le serveur.

### Les six scénarios demandés

| Scénario | Vérifications marquantes |
|---|---|
| 1. De la demande à l'espace | Deux paiements partiels ; le dernier est validé deux fois en même temps : une seule activation |
| 2. Promotion, classe, copie | Import avec quota, copie versionnée, report au carnet sans double compte |
| 3. A et B étanches | 29 collections, lecture et écriture ; fichiers ; écriture hors ligne après un changement d'établissement |
| 4. Aucun double encaissement | Même référence, mauvaise devise, événement répété ou falsifié, avoirs bornés, numéros sans trou |
| 5. Expiration | A en lecture seule, B inchangé, export gardé, réouverture après règlement |
| 6. Migration | Deux passages, totaux comparés, restauration |

### Incidents trouvés et corrigés pendant ces essais

- iPhone : l'application se fermait à la demande du second facteur (adresse de retour absente). Corrigé, avec un test.
- Téléphone : le propriétaire ne pouvait pas quitter la console. Corrigé, avec un test.
- `Africa/Nouakchott` était absent de la base de fuseaux livrée : les heures suivaient Alger. Corrigé, avec un test.
- La commande du propriétaire échouait sur émulateur avec un téléphone. Corrigée.
- Ordinateur : le contenu des panneaux était serré au centre. Corrigé, avec un test.

### Versions Release

| Cible | Résultat |
|---|---|
| Web | ✅ aucune adresse locale ni compte fictif dans les fichiers |
| APK, toutes architectures | ✅ 184 Mo, clé de test ; jamais lancé, pour ne pas joindre la production |
| iPhone signé | ⛔ aucun certificat Apple |

### Contrôles GitHub

[Exécution du commit `52ee037`](https://github.com/taghle24226/Unitrack/actions/runs/51539082728) : cinq contrôles réussis sur six (format et
tests, règles et isolation, web, Android, parcours Chrome). Le sixième, la construction iPhone, **n'a pas démarré** : GitHub n'avait
pas de machine macOS libre. Il doit réussir avant l'intégration dans `main`.

### Non mesuré

- Recherche par le sens (e5) sur le nouveau jeu de rejet : le modèle de 123 Mo n'est plus sur ce Mac.
- Téléphones réels, lecteurs d'écran, fenêtres du système.

---

## Session du 24 décembre 2026 — refonte Glass, règles métier, recherche

Mac Apple Silicon M5 16 Go, Flutter 3.50.0, Xcode 27.3, émulateurs Firebase locaux, comptes fictifs.
Détail par parcours : [QA_MATRIX.md](QA_MATRIX.md).

| Suite | Réussis | Échoués | Ignorés |
|---|---|---|---|
| Référence avant modification, `flutter test` / `npm test` | 75 / 43 | 0 | 0 |
| Défauts reproduits sur l'ancien code | 7 échecs attendus sur 7 | — | — |
| `flutter test` | 215 | 0 | 1 (jetons e5 : demande le modèle, réussi avec lui) |
| Règles Firestore, Storage et migration | 64 | 0 | 0 |
| Parcours complet, iPhone 17e (iOS 27.3) | 1 | 0 | — |
| Parcours complet, Android (API 37) | 1 | 0 | — |
| Parcours complet, Chrome 159 | 1 | 0 | — |
| Modèle e5 sur iPhone 17e | 1 | 0 | — |
| Modèle e5 sur Android | 1 | 0 | — |
| Rappels système, Android / iOS | 1 / 1 | 0 | — |

Le parcours enchaîne : connexion, recherche dans un vrai PDF et ouverture à la bonne page, assistant cité, rendu avec fichier,
message hors connexion, mode sombre, arabe, arrière-plan, correction, cours publié et brouillon, notes saisies puis modifiées
puis effacées, appel et annulation, validation d'un compte, publication, rectification motivée, autre promotion, route
interdite, bulletin publié et inscription. Les écritures sont relues sur le serveur.

### Relancer

Émulateurs et données fictives démarrés ([README](../README.md)) :

```bash
flutter drive -d <appareil> --driver test_driver/integration_test.dart --target integration_test/parcours_test.dart --dart-define=USE_FIREBASE_EMULATORS=true
```

Navigateur, avec un `chromedriver` de la même version que Chrome sur le port 4444 :

```bash
flutter drive -d web-server --browser-name chrome --driver test_driver/integration_test.dart --target integration_test/parcours_test.dart --dart-define=USE_FIREBASE_EMULATORS=true
```

Fluidité, en Profile :

```bash
flutter drive --profile --no-dds -d <appareil> --driver test_driver/mesures.dart --target integration_test/defilement_test.dart
```

Rappels, une fois les notifications autorisées pour l'application :

```bash
flutter test integration_test/rappels_test.dart -d <appareil>
```

### Fluidité du défilement

Liste de 300 cartes, six glissements, durée de rendu d'une image. Moyenne / 90ᵉ centile.

| Appareil | Verre | Opaque | Images perdues au rendu, verre |
|---|---|---|---|
| Simulateur iPhone 17e, Debug, processeur graphique du Mac | 2,1 / 3,1 ms | 1,0 / 1,6 ms | 0 sur 299 |
| Émulateur Android, Profile, rendu logiciel | 798 / 887 ms | 293 / 318 ms | 85 sur 86 |

L'émulateur Android n'avait pas de carte graphique : ses durées ne disent rien d'un vrai téléphone, seul le rapport compte. Le
verre coûte deux à trois fois plus cher qu'une surface opaque. L'application passe d'elle-même en opaque si trop d'images
sont en retard. Aucune mesure sur appareil physique.

### Builds

| Cible | Résultat |
|---|---|
| APK Debug et Profile | ✅ |
| iOS simulateur Debug | ✅ |
| Web Release | ✅ 7,0 Mo de code, aucune adresse locale incluse |
| iPhone signé | ⛔ aucun certificat Apple |

### Incidents

- Premier parcours Android en échec : l'émulateur était en mode avion. Relancé une fois le réseau rétabli.
- Deuxième essai bloqué au lancement, Mac très chargé : arrêté puis relancé.
- Les tests de règles ont montré qu'un fichier déposé pouvait être remplacé : règle corrigée.
- La relecture à l'œil du PDF arabe a montré des lettres détachées que les tests ne voyaient pas : corrigé.

---

## Session du 19 décembre 2026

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

## Version web et retrait de macOS / Windows (21 décembre 2026)

Après le passage aux fichiers lus en mémoire (nécessaire au navigateur), tout a été relancé :

| Suite | Réussis | Échoués |
|---|---|---|
| `flutter test` (avec les nouveaux tests de retour à la page demandée) | 75 | 0 |
| Parcours complet, iPhone 17e (iOS 27.3) | 1 | 0 |
| Parcours complet, Android (AVD Medium Phone, API 37) | 1 | 0 |

Vérifié à la main dans un navigateur, contre les émulateurs Firebase :

| Vérification | Web |
|---|---|
| Build `flutter build web --release` | ✅ |
| Sans configuration web : message clair au lieu d'une page blanche | ✅ |
| Connexion étudiant et enseignant | ✅ |
| Rechargement de la page : session conservée, même écran | ✅ (`localhost`, mode debug, voir [WEB_SETUP](WEB_SETUP.md)) |
| Adresse directe (`/etudiant/notes`) et bouton Retour du navigateur | ✅ |
| Rendu de devoir avec fichier joint, relu dans Storage (contenu et type) | ✅ |
| Correction par l'enseignant, ouverture du fichier | ✅ |
| Bulletin PDF téléchargé (PDF valide, nom correct) | ✅ |
| Largeur téléphone (390 px) et ordinateur | ✅ |
| Chrome, Safari et Firefox séparément | ⬜ un seul moteur testé |
| Vrai projet Firebase | ⛔ application web à déclarer dans la console |

Captures : [iOS](captures/ios) · [Android](captures/android).
