# Matrice de vérification

Session du 24 décembre 2026. Mac Apple Silicon M5, Flutter 3.50.0, Xcode 27.3. Comptes fictifs et émulateurs Firebase locaux
uniquement. Le projet Firebase réel n'a été ni lu, ni modifié.

**Preuves** — E2E : `integration_test/parcours_test.dart` sur appareil virtuel · UI : `test/widget` · U : `test/unit` ·
R : `firebase_tests` (règles réelles, émulateur).
**Résultats** — ✅ conforme · ⚠️ partiel · ⬜ non vérifié · ⛔ impossible en l'état · — sans objet.

Les résultats antérieurs à cette session sont dans [TEST_REPORT.md](TEST_REPORT.md).

## 1. Authentification

| Parcours | Préconditions | Attendu | Android | iOS | Web | Preuve |
|---|---|---|---|---|---|---|
| Connexion des trois rôles | Compte validé | Accueil du rôle | ✅ | ✅ | ✅ | E2E, UI |
| Mauvais mot de passe | — | Message clair, saisie gardée | ✅ | ✅ | ✅ | E2E, UI |
| Inscription étudiant | Email libre | Accès direct à sa promotion | ✅ | ✅ | ✅ | E2E, UI, R |
| Inscription enseignant | — | Compte en attente | ⚠️ | ⚠️ | ⚠️ | UI, R |
| Inscription scolarité | — | Compte en attente | ⚠️ | ⚠️ | ⚠️ | R |
| Compte en attente | Non validé | Aucune donnée, écran dédié | ✅ | ✅ | ✅ | E2E, R |
| Validation par la scolarité | Compte en attente | Compte utilisable | ✅ | ✅ | ✅ | E2E, UI, R |
| Mot de passe oublié | — | Ne dit pas si le compte existe | ⚠️ | ⚠️ | ⚠️ | Affichage (UI) ; aucun email envoyé |
| Déconnexion, autre compte | Session ouverte | Aucune donnée du précédent | ✅ | ✅ | ✅ | E2E, UI |
| Route d'un autre rôle | Connecté | Retour à son accueil | ✅ | ✅ | ✅ | E2E, UI, U |
| Google | OAuth absent | Bouton masqué | ✅ | ✅ | ✅ | Voir « Interventions » |

## 2. Étudiant

| Parcours | Préconditions | Attendu | Android | iOS | Web | Preuve |
|---|---|---|---|---|---|---|
| Accueil et Aujourd'hui | Emploi du temps publié | Prochain cours, salle, devoirs urgents | ✅ | ✅ | ✅ | E2E, UI, U |
| Cours publié / brouillon | Cours de l'enseignant | Le publié seul est visible | ✅ | ✅ | ✅ | E2E, R |
| Ouvrir un PDF à la page citée | PDF avec texte | Page 3 et passage affichés | ✅ | ✅ | ✅ | E2E |
| PDF scanné | PDF sans texte | « Non indexé » | ✅ | ✅ | ✅ | E2E, UI |
| Rendre un devoir | Avant l'échéance | Reçu, heure du serveur | ✅ | ✅ | ✅ | E2E, UI, R |
| Pièce jointe | Fichier < 20 Mo | Relue à l'identique | ✅ | ✅ | ✅ | E2E, R |
| Sélecteur de fichiers système | — | Fichier choisi | ⬜ | ⬜ | ⬜ | Fenêtre du système, non automatisée |
| Échéance exacte, horloge fausse | — | Heure du serveur seule | ✅ | ✅ | ✅ | U, R, UI |
| Double envoi | — | Un seul rendu | ✅ | ✅ | ✅ | R |
| Correction | Rendu corrigé | Note et commentaire après reconnexion | ✅ | ✅ | ✅ | E2E, UI |
| Notes, seuils 12 et 8,5 | Barème réglé | Statut selon le barème | ✅ | ✅ | ✅ | UI, U |
| Deux semestres | S1 à 8, S2 à 16 | 8 et 16, 12 dans la vue globale | ✅ | ✅ | ✅ | UI |
| Objectifs et simulation | — | Note conseillée vérifiée par recalcul | ✅ | ✅ | ✅ | UI, U |
| Absences, emploi du temps | — | Données de sa promotion | ✅ | ✅ | ✅ | E2E, UI, R |
| Discussion hors connexion | Réseau coupé | Affiché, puis envoyé au retour | ✅ | ✅ | ✅ | E2E |
| Bulletin | Résultats publiés | Moyenne et version publiées | ✅ | ✅ | ✅ | E2E |
| Bulletin PDF | Arabe, noms longs, 30 matières | Lisible, en-tête répété | ✅ | ✅ | ✅ | U, relu à l'œil |
| Feuille de partage du PDF | — | Fichier partagé | ⬜ | ⬜ | ⬜ | Fenêtre du système |
| Notifications | — | Bon contenu, préférences suivies | ✅ | ✅ | ✅ | UI |

## 3. Enseignant

| Parcours | Préconditions | Attendu | Android | iOS | Web | Preuve |
|---|---|---|---|---|---|---|
| Accueil | Séance à venir | Prochaine séance, appel direct | ✅ | ✅ | ✅ | E2E, UI |
| Cours : brouillon puis publication | Matière affectée | Visible une fois publié | ✅ | ✅ | ✅ | E2E, UI, R |
| Devoir avec échéance | — | Bonne promotion | ✅ | ✅ | ✅ | UI, R |
| Correction d'un rendu | Rendu reçu | Note enregistrée, rendu figé | ✅ | ✅ | ✅ | E2E, UI, R |
| Notes : saisir, modifier, effacer | — | Relues sur le serveur | ✅ | ✅ | ✅ | E2E, UI, R |
| Appel, annulation d'absence | — | Ajoutée puis retirée | ✅ | ✅ | ✅ | E2E, UI, R |
| Matière d'un collègue | Non affecté | Refus | ✅ | ✅ | ✅ | R |

## 4. Scolarité

| Parcours | Préconditions | Attendu | Android | iOS | Web | Preuve |
|---|---|---|---|---|---|---|
| Accueil | — | Comptes en attente, conflits, résultats prêts | ✅ | ✅ | ✅ | E2E, UI |
| Modules, matières, crédits | — | Enregistrés | ✅ | ✅ | ✅ | UI, R |
| Barème | Total ≠ 100 % | Refus | ✅ | ✅ | ✅ | UI, U |
| Conflit salle, enseignant, promotion | — | Signalé avant publication | ✅ | ✅ | ✅ | UI, U |
| Publication, puis rectification | Notes saisies | Version 1, puis 2 avec motif | ✅ | ✅ | ✅ | E2E, UI, U, R |
| Double clic, deux agents | — | Une seule publication | ✅ | ✅ | ✅ | U, R |
| Panne entre deux lots, 401 résultats | — | Invisible, puis reprise | ✅ | ✅ | ✅ | U, R |
| Statistiques | — | Affichées sans erreur | ✅ | ✅ | ✅ | E2E |

## 5. Transversal

| Parcours | Préconditions | Attendu | Android | iOS | Web | Preuve |
|---|---|---|---|---|---|---|
| Autre promotion | Compte L3 | Rien de la L2 | ✅ | ✅ | ✅ | E2E, R |
| Deux années, redoublement | Même matière | Deux notes, aucune année devinée | ✅ | ✅ | ✅ | U, R |
| Base vide, erreur, chargement | — | Message utile, « Réessayer » | ✅ | ✅ | ✅ | UI |
| Session expirée | — | Retour à la connexion | ✅ | ✅ | ✅ | UI |
| Arrière-plan et reprise | — | Écran conservé | ✅ | ✅ | — | E2E |
| Fichier > 20 Mo, dossier d'un autre, remplacement | — | Refus | ✅ | ✅ | ✅ | R |
| Français, arabe, anglais | — | Aucun texte manquant | ✅ | ✅ | ✅ | U, E2E |
| 320, 390, 768, 1440 px, texte à 200 % | — | Aucun débordement | ✅ | ✅ | ✅ | UI |
| Transparence réduite, contraste, appareil lent | — | Surfaces opaques | ✅ | ✅ | ✅ | UI |
| Cibles de 48 px et libellés | — | Conformes | ✅ | ✅ | ✅ | UI |
| VoiceOver, TalkBack | — | Parcours à l'oreille | ⬜ | ⬜ | ⬜ | Essai humain requis |
| Rappel d'échéance affiché par le système | Autorisation | Affiché à l'heure | ✅ | ✅ | — | `rappels_test.dart` |
| Export calendrier | — | Fuseau et identifiant corrects | ⚠️ | ⚠️ | ⚠️ | U ; import dans un agenda réel non essayé |
| Recherche lexicale | — | Page citée, droits respectés | ✅ | ✅ | ✅ | E2E, UI, U |
| Recherche par le sens (e5) | Modèle installé | Vecteurs conformes | ✅ | ✅ | — | `modele_e5_test.dart` |
| Assistant sans modèle | — | Extrait exact, ou absence dite | ✅ | ✅ | ✅ | E2E, UI, U |
| Assistant avec Qwen3 | Service local | Citations contrôlées | ⬜ | ⬜ | — | Mac : [IA.md](IA.md) |
| Téléphone physique | — | — | ⬜ | ⬜ | — | Aucun appareil branché |

Une ligne prouvée seulement par UI, U ou R est vérifiée dans le code commun, pas sur chaque appareil.

## Interventions humaines

| Sujet | Ce qui manque |
|---|---|
| Firebase de production | Déployer les règles ([MIGRATION.md](MIGRATION.md)) ; état actuel des règles non confirmé |
| Google, Android | Activer Google dans Firebase Auth, enregistrer l'empreinte SHA de la clé, nouveau `google-services.json` |
| Google, iOS | `GIDClientID` et schéma d'URL ; application iOS à enregistrer sous `com.sup.uniTrack` ; « Se connecter avec Apple » |
| Google, web | Application web déclarée, domaine autorisé |
| iPhone réel | Certificat Apple |
| Play Store | Identifiant autre que `com.example.*`, clé de signature |
| Établissement | Règlement de compensation, d'absence et de retard ; fuseau horaire (`Africa/Algiers` par défaut) |
