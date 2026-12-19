# Audit initial

État du commit `228c0da` avant toute modification.

## Mesures de départ

| Vérification | Résultat |
|---|---|
| `flutter analyze` | ❌ 142 remarques |
| `flutter test` | 1 test, vide |
| Build Android debug | ❌ échec (Gradle 8.14 / JDK 25) |
| Build iOS simulateur | ✅ |
| Règles Firebase, CI | absentes |

Architecture : Flutter, Riverpod, go_router, Firebase (Auth, Firestore, Storage). Trois espaces : étudiant, enseignant,
scolarité. Seules l'authentification et la collection `utilisateurs` utilisaient réellement Firebase.

Gravité : **P0** bloquant ou sécurité · **P1** fonction cassée · **P2** gênant · **P3** qualité.

**33 problèmes** : 7 P0, 13 P1, 10 P2, 3 P3.

### 1. [P0] Le build Android échoue

- **Où** : android/gradle/wrapper, settings.gradle.kts
- **Cause** : Gradle 8.14 incompatible avec le JDK 25 d'Android Studio
- **Reproduction** : `flutter build apk --debug`
- **Correction** : Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20 ; `file_picker` 10.3.10 (l'ancienne version compilait contre Android 34)

### 2. [P0] Les écrans affichent des données inventées

- **Où** : tous les écrans hors connexion
- **Cause** : Listes codées en dur : notes, absences, matières, devoirs, discussions, emploi du temps, notifications, statistiques
- **Reproduction** : Se connecter avec n'importe quel compte : mêmes données
- **Correction** : `UniTrackRepository` et flux Firestore pour chaque écran

### 3. [P0] Les enregistrements n'enregistrent rien

- **Où** : creer_cours, creer_devoir, saisir_notes, saisir_absences, corriger_rendu, rendu, config_calcul, publier_resultats, publier_edt
- **Cause** : `Future.delayed` suivi d'un faux message de succès
- **Reproduction** : Enregistrer, quitter, revenir
- **Correction** : Écritures Firestore réelles, erreurs affichées, gestion hors connexion

### 4. [P0] Le bulletin PDF contient de fausses notes

- **Où** : bulletin_screen, pdf_service
- **Cause** : Notes codées en dur
- **Reproduction** : Télécharger un bulletin
- **Correction** : Bulletin généré depuis les résultats publiés ; police embarquée pour les accents

### 5. [P0] N'importe qui peut devenir Scolarité ou Enseignant

- **Où** : register_screen, absence de règles
- **Cause** : Rôle choisi librement, aucune validation
- **Reproduction** : S'inscrire en choisissant « Scolarité »
- **Correction** : Comptes du personnel en attente de validation, dans l'application et dans les règles

### 6. [P0] Aucune règle Firestore ni Storage dans le dépôt

- **Où** : firestore.rules, storage.rules
- **Cause** : Fichiers absents
- **Reproduction** : Lire `firebase.json`
- **Correction** : Règles par rôle, 43 tests

### 7. [P0] Aucun contrôle de rôle dans la navigation

- **Où** : auth_provider (routeur)
- **Cause** : Seule la présence d'une session était vérifiée
- **Reproduction** : Ouvrir `/scolarite/resultats` avec un compte étudiant
- **Correction** : Garde par rôle dans `router.dart`

### 8. [P1] Retour à la connexion après une inscription réussie

- **Où** : auth_service, auth_provider
- **Cause** : Le profil était lu avant d'être écrit
- **Reproduction** : S'inscrire
- **Correction** : Le flux attend le profil ; une session sans profil est refermée avec un message

### 9. [P1] Écran noir en quittant les notifications

- **Où** : notifications_screen
- **Cause** : `Navigator.pop` après `context.go`
- **Reproduction** : Notifications puis retour
- **Correction** : Navigation par pile (`push`)

### 10. [P1] Le bouton retour d'Android ferme l'application ; pas de retour par glissement sur iOS

- **Où** : tous les écrans
- **Cause** : `context.go` partout
- **Reproduction** : Ouvrir un écran, appuyer sur retour
- **Correction** : `context.ouvrir` / `maybePop`

### 11. [P1] Plantage après fermeture d'un écran

- **Où** : login, register, forgot_password, chat_room
- **Cause** : `setState` après `dispose`
- **Reproduction** : Quitter pendant un chargement
- **Correction** : Vérification de `mounted`

### 12. [P1] Déconnexion impossible si Google échoue

- **Où** : auth_service
- **Cause** : Exception avant `signOut` de Firebase
- **Reproduction** : Se déconnecter sans session Google
- **Correction** : Les deux déconnexions sont indépendantes

### 13. [P1] Connexion Google non fonctionnelle

- **Où** : google-services.json, GoogleService-Info.plist
- **Cause** : Aucun identifiant OAuth dans le projet Firebase
- **Reproduction** : Appuyer sur « Continuer avec Google »
- **Correction** : Bouton masqué tant que `GOOGLE_SIGN_IN` n'est pas activé

### 14. [P1] Erreurs techniques montrées à l'utilisateur

- **Où** : écrans d'authentification
- **Cause** : Exception affichée telle quelle
- **Reproduction** : Mauvais mot de passe
- **Correction** : Messages en français ; la réinitialisation ne révèle plus si un compte existe

### 15. [P1] Le barème plafonne les matières sans TP à 12/20

- **Où** : config_calcul_model
- **Cause** : Poids par défaut 0 / 0 / 0,6
- **Reproduction** : Calculer une matière sans TP notée 20
- **Correction** : 40 / 60 ; total de 100 % exigé

### 16. [P1] Le type de note « examen » est perdu

- **Où** : devoir_model, écrans
- **Cause** : Clé `exam` d'un côté, `examen` de l'autre
- **Reproduction** : Créer un devoir de type examen
- **Correction** : Clé unique, lecture des deux formes

### 17. [P1] Plantage sur un document Firestore incomplet

- **Où** : models/*
- **Cause** : Conversions non vérifiées (`Timestamp`, nombres)
- **Reproduction** : Document sans date
- **Correction** : Lecture tolérante (`parse.dart`)

### 18. [P1] Boutons sans action

- **Où** : réglages (3 interrupteurs), discussions (recherche, infos, pièce jointe), cours et devoirs (fichier), « Étudiants », « Statistiques », « Modifier » des crédits
- **Cause** : Gestionnaires vides ou mauvaise destination
- **Reproduction** : Appuyer sur ces boutons
- **Correction** : Tous branchés ; écrans Utilisateurs, Statistiques, Mes cours et Rendus ajoutés

### 19. [P1] Un devoir ouvre toujours le devoir 1

- **Où** : devoirs_screen, tableaux de bord
- **Cause** : Identifiants fictifs dans les liens
- **Reproduction** : Ouvrir le deuxième devoir
- **Correction** : Identifiants réels

### 20. [P1] Seules 5 promotions sur 13 sont publiables

- **Où** : publier_resultats, publier_edt
- **Cause** : Liste codée en dur
- **Reproduction** : Ouvrir la liste
- **Correction** : Liste commune des 13 promotions

### 21. [P2] Un devoir expire à minuit le matin même

- **Où** : creer_devoir
- **Cause** : Heure absente
- **Reproduction** : Choisir aujourd'hui
- **Correction** : 23 h 59

### 22. [P2] Emploi du temps : fin avant le début acceptée

- **Où** : publier_edt
- **Cause** : Aucune validation
- **Reproduction** : Saisir 10:00 → 08:00
- **Correction** : Horaires et chevauchements contrôlés

### 23. [P2] Compteur de notifications figé

- **Où** : dashboard, notification_provider
- **Cause** : Lecture du `notifier` au lieu de l'état
- **Reproduction** : Tout marquer comme lu
- **Correction** : État observé, conservé dans Firestore

### 24. [P2] Double appui : deux écrans empilés

- **Où** : navigation
- **Cause** : Aucune protection
- **Reproduction** : Double appui sur une carte
- **Correction** : Une seule ouverture à la fois

### 25. [P2] Saisie perdue sans avertissement

- **Où** : formulaires
- **Cause** : Aucun contrôle
- **Reproduction** : Retour pendant une saisie
- **Correction** : Confirmation avant de quitter

### 26. [P2] Android Release sans accès réseau

- **Où** : AndroidManifest.xml
- **Cause** : Permission INTERNET seulement en debug
- **Reproduction** : Installer une version Release
- **Correction** : Permission ajoutée

### 27. [P2] Icône iOS avec coins noirs

- **Où** : AppIcon.appiconset
- **Cause** : Icône pré-arrondie
- **Reproduction** : Écran d'accueil iOS
- **Correction** : Icônes pleines

### 28. [P2] Mode sombre illisible sur la connexion

- **Où** : écrans d'authentification
- **Cause** : Couleurs claires codées en dur
- **Reproduction** : Activer le mode sombre
- **Correction** : Couleurs du thème

### 29. [P2] Contenu sous l'encoche, cibles trop petites, éléments non lus par VoiceOver/TalkBack

- **Où** : tableaux de bord, en-têtes
- **Cause** : Pas de `SafeArea`, zones < 44 pt, aucun libellé
- **Reproduction** : Petit iPhone, lecteur d'écran
- **Correction** : Corrigé et testé automatiquement

### 30. [P2] Réglages inaccessibles hors connexion à un compte

- **Où** : routeur
- **Cause** : Redirection vers la connexion
- **Reproduction** : Réglages depuis la connexion
- **Correction** : Écran autorisé

### 31. [P3] Aucun test réel, aucune CI

- **Où** : test/, .github
- **Cause** : Un seul test vide
- **Reproduction** : `flutter test`
- **Correction** : Tests ajoutés (TEST_REPORT.md) ; CI écrite, publication en attente (FINAL_REPORT.md)

### 32. [P3] Dépendances inutilisées

- **Où** : pubspec.yaml
- **Cause** : firebase_messaging, cloud_functions, printing, générateurs
- **Reproduction** : `flutter pub deps`
- **Correction** : Retirées

### 33. [P3] Nom « uni_track » affiché sur Android, cible iOS 13

- **Où** : manifest, Xcode
- **Cause** : Valeurs du modèle
- **Reproduction** : Écran d'accueil
- **Correction** : « UniTrack », iOS 15
