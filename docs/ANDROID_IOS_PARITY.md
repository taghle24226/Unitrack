# Parité Android / iOS

Les deux plateformes partagent le même code Dart, comme la version web (voir [WEB_SETUP](WEB_SETUP.md) pour ses différences). « E2E » désigne le parcours `integration_test/parcours_test.dart`, exécuté sur
appareil virtuel contre les émulateurs Firebase ; « UI » désigne les tests d'interface automatisés.

✅ Vérifié et réussi · ⚠️ Partiellement vérifié · ⬜ Non testé · ⛔ Bloqué

| Fonctionnalité | Android | iOS | Implémentation | Tests | Différences |
|---|---|---|---|---|---|
| Connexion, erreurs, déconnexion | ✅ | ✅ | Firebase Auth | E2E, UI | iOS propose d'enregistrer le mot de passe dans le trousseau |
| Inscription et validation du personnel | ✅ | ✅ | Auth + règles | UI, règles ; écran d'attente en E2E | Aucune |
| Mot de passe oublié | ✅ | ✅ | Firebase Auth | E2E : lien créé dans l'émulateur ; aucun email réel | Aucune |
| Console du propriétaire, second facteur | ✅ | ✅ | `functions`, Firebase Auth | E2E, UI | iPhone réel : clé APNs nécessaire |
| Plusieurs établissements, classes, QCM | ✅ | ✅ | `functions`, Firestore | E2E, UI | Aucune |
| Examens, charge, logo, procès-verbal | ✅ | ✅ | `functions`, Firestore, `pdf` | E2E, UI, unitaires | Feuille de partage du système |
| Session conservée au redémarrage | ✅ | ✅ | Firebase Auth | Relance de l'application | Stockage chiffré propre à chaque système |
| Connexion Google | ⛔ | ⛔ | Présente, masquée | — | Identifiants OAuth absents du projet Firebase |
| Tableaux de bord (3 rôles) | ✅ | ✅ | `TableauDeBord` | E2E, UI | Police système |
| Matières et cours | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Devoirs : rendre, corriger, relire | ✅ | ✅ | Firestore | E2E, UI, règles | Aucune |
| Envoi d'un fichier | ✅ | ✅ | Storage | E2E (envoi et relecture) | Aucune |
| Sélecteur de fichiers du système | ⬜ | ⬜ | `file_picker` | Fenêtre système non automatisée | Fichiers (iOS) / Documents (Android) |
| Notes et moyennes | ✅ | ✅ | Firestore, `CalculService` | E2E, UI, unitaires | Aucune |
| Absences | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Emploi du temps | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Discussions, message hors connexion | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Objectifs et simulation | ✅ | ✅ | Calcul local | E2E, UI | Aucune |
| Bulletin à l'écran | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Bulletin PDF | ✅ | ✅ | `pdf`, `share_plus` | Unitaires (glyphes, pages), relu à l'œil | Feuille de partage du système |
| Notifications dans l'application | ✅ | ✅ | Calculées depuis Firestore | E2E, UI | Aucune |
| Rappels d'échéance | ✅ | ✅ | `flutter_local_notifications` | `rappels_test.dart` | Android : à quelques minutes près ; absents du web |
| Aujourd'hui, export calendrier | ✅ | ✅ | Calcul local, `share_plus` | E2E, unitaires | Le web télécharge le fichier |
| Recherche lexicale, assistant sans modèle | ✅ | ✅ | Sur l'appareil | E2E, UI, unitaires | Aucune |
| Recherche par le sens (e5) | ✅ | ✅ | `flutter_onnxruntime` | `modele_e5_test.dart` | iOS 16 minimum ; absente du web |
| Notifications push | ⬜ | ⬜ | Non implémentées | — | — |
| Barème, crédits, matières | ✅ | ✅ | Firestore | E2E (affichage), UI (enregistrement) | Aucune |
| Publication EDT et résultats | ✅ | ✅ | Firestore | E2E (affichage), UI (enregistrement) | Aucune |
| Utilisateurs et statistiques | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Thème sombre, langue, affichage de droite à gauche | ✅ | ✅ | Préférences locales | E2E, UI | Français, arabe et anglais complets |
| Retour | ✅ | ✅ | `go_router` | E2E, UI | Touche ou geste Android, glissement iOS |
| Accessibilité : libellés, cibles, texte agrandi | ⚠️ | ⚠️ | Material | UI | VoiceOver et TalkBack non essayés à la main |
