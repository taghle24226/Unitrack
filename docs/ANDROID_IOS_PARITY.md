# Parité Android / iOS

Les deux plateformes partagent le même code Dart, comme la version web (voir [WEB_SETUP](WEB_SETUP.md) pour ses différences). « E2E » désigne le parcours `integration_test/parcours_test.dart`, exécuté sur
appareil virtuel contre les émulateurs Firebase ; « UI » désigne les tests d'interface automatisés.

✅ Vérifié et réussi · ⚠️ Partiellement vérifié · ⬜ Non testé · ⛔ Bloqué

| Fonctionnalité | Android | iOS | Implémentation | Tests | Différences |
|---|---|---|---|---|---|
| Connexion, erreurs, déconnexion | ✅ | ✅ | Firebase Auth | E2E, UI | iOS propose d'enregistrer le mot de passe dans le trousseau |
| Inscription et validation du personnel | ✅ | ✅ | Auth + règles | UI, règles ; écran d'attente en E2E | Aucune |
| Mot de passe oublié | ⚠️ | ⚠️ | Firebase Auth | Affichage seulement ; aucun email envoyé | Aucune |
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
| Prédiction et simulateur | ✅ | ✅ | Calcul local | E2E, UI | Aucune |
| Bulletin à l'écran | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Bulletin PDF | ✅ | ✅ | `pdf`, `share_plus` | Manuel | Feuille de partage du système |
| Notifications dans l'application | ✅ | ✅ | Calculées depuis Firestore | E2E, UI | Aucune |
| Notifications push | ⬜ | ⬜ | Non implémentées (absentes du projet d'origine) | — | — |
| Barème, crédits, matières | ✅ | ✅ | Firestore | E2E (affichage), UI (enregistrement) | Aucune |
| Publication EDT et résultats | ✅ | ✅ | Firestore | E2E (affichage), UI (enregistrement) | Aucune |
| Utilisateurs et statistiques | ✅ | ✅ | Firestore | E2E, UI | Aucune |
| Thème sombre, langue, affichage de droite à gauche | ✅ | ✅ | Préférences locales | E2E, UI | Traduction partielle en arabe et anglais |
| Retour | ✅ | ✅ | `go_router` | E2E, UI | Touche ou geste Android, glissement iOS |
| Accessibilité : libellés, cibles, texte agrandi | ⚠️ | ⚠️ | Material | UI | VoiceOver et TalkBack non essayés à la main |
