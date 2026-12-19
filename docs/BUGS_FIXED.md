# Corrections

Chaque numéro renvoie à [AUDIT_INITIAL.md](AUDIT_INITIAL.md).

| N° | Gravité | Problème | Correction |
|---|---|---|---|
| 1 | P0 | Le build Android échoue | Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20 ; `file_picker` 10.3.10 (l'ancienne version compilait contre Android 34) |
| 2 | P0 | Les écrans affichent des données inventées | `UniTrackRepository` et flux Firestore pour chaque écran |
| 3 | P0 | Les enregistrements n'enregistrent rien | Écritures Firestore réelles, erreurs affichées, gestion hors connexion |
| 4 | P0 | Le bulletin PDF contient de fausses notes | Bulletin généré depuis les résultats publiés ; police embarquée pour les accents |
| 5 | P0 | N'importe qui peut devenir Scolarité ou Enseignant | Comptes du personnel en attente de validation, dans l'application et dans les règles |
| 6 | P0 | Aucune règle Firestore ni Storage dans le dépôt | Règles par rôle, 43 tests |
| 7 | P0 | Aucun contrôle de rôle dans la navigation | Garde par rôle dans `router.dart` |
| 8 | P1 | Retour à la connexion après une inscription réussie | Le flux attend le profil ; une session sans profil est refermée avec un message |
| 9 | P1 | Écran noir en quittant les notifications | Navigation par pile (`push`) |
| 10 | P1 | Le bouton retour d'Android ferme l'application ; pas de retour par glissement sur iOS | `context.ouvrir` / `maybePop` |
| 11 | P1 | Plantage après fermeture d'un écran | Vérification de `mounted` |
| 12 | P1 | Déconnexion impossible si Google échoue | Les deux déconnexions sont indépendantes |
| 13 | P1 | Connexion Google non fonctionnelle | Bouton masqué tant que `GOOGLE_SIGN_IN` n'est pas activé |
| 14 | P1 | Erreurs techniques montrées à l'utilisateur | Messages en français ; la réinitialisation ne révèle plus si un compte existe |
| 15 | P1 | Le barème plafonne les matières sans TP à 12/20 | 40 / 60 ; total de 100 % exigé |
| 16 | P1 | Le type de note « examen » est perdu | Clé unique, lecture des deux formes |
| 17 | P1 | Plantage sur un document Firestore incomplet | Lecture tolérante (`parse.dart`) |
| 18 | P1 | Boutons sans action | Tous branchés ; écrans Utilisateurs, Statistiques, Mes cours et Rendus ajoutés |
| 19 | P1 | Un devoir ouvre toujours le devoir 1 | Identifiants réels |
| 20 | P1 | Seules 5 promotions sur 13 sont publiables | Liste commune des 13 promotions |
| 21 | P2 | Un devoir expire à minuit le matin même | 23 h 59 |
| 22 | P2 | Emploi du temps : fin avant le début acceptée | Horaires et chevauchements contrôlés |
| 23 | P2 | Compteur de notifications figé | État observé, conservé dans Firestore |
| 24 | P2 | Double appui : deux écrans empilés | Une seule ouverture à la fois |
| 25 | P2 | Saisie perdue sans avertissement | Confirmation avant de quitter |
| 26 | P2 | Android Release sans accès réseau | Permission ajoutée |
| 27 | P2 | Icône iOS avec coins noirs | Icônes pleines |
| 28 | P2 | Mode sombre illisible sur la connexion | Couleurs du thème |
| 29 | P2 | Contenu sous l'encoche, cibles trop petites, éléments non lus par VoiceOver/TalkBack | Corrigé et testé automatiquement |
| 30 | P2 | Réglages inaccessibles hors connexion à un compte | Écran autorisé |
| 31 | P3 | Aucun test réel, aucune CI | Tests ajoutés (TEST_REPORT.md) ; CI écrite, publication en attente (FINAL_REPORT.md) |
| 32 | P3 | Dépendances inutilisées | Retirées |
| 33 | P3 | Nom « uni_track » affiché sur Android, cible iOS 13 | « UniTrack », iOS 15 |

## Fichiers retirés ou déplacés

- `lib/core/providers/edt_provider.dart` (emploi du temps fictif) : retiré, remplacé par `donnees_providers.dart`.
- `lib/features/auth/providers/auth_provider.dart` : devenu `lib/core/router.dart` et `session_provider.dart`.

L'ancien contenu reste dans l'historique Git. `module_card.dart`, `note_chip.dart` et `firestore_service.dart` ne sont plus
utilisés mais ont été conservés.
