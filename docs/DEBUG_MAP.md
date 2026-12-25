# Carte de diagnostic

De l'écran au fichier à ouvrir, puis au test à lancer. `node tool/carte.mjs` vérifie que chaque chemin, route, provider, action et code
cité ici existe encore. Le contrôle GitHub le lance à chaque envoi.

## 1. Partir d'une référence

Un message d'erreur inattendu affiche une référence `UT-XXXXXXXX` et un bouton **Copier la référence**. Elle est aussi dans le journal du
serveur, sans aucune donnée privée.

```bash
node tool/diagnostic.mjs UT-XXXXXXXX firebase_tests/journal.jsonl
```

La commande donne l'action, le code, la durée, le fichier serveur, les écrans et les tests concernés. En exploitation, le journal est
celui de Cloud Logging, exporté en JSON : filtrez sur `jsonPayload.reference`.

| Champ du journal | Sens |
|---|---|
| `nature` | `appel` (succès ou refus prévu) ou `incident` (panne) |
| `module`, `action`, `code` | Où, quoi, et le motif stable |
| `dureeMs`, `lectures`, `tentative` | Lenteur, coût Firestore, reprise |
| `acteur` | Empreinte du compte, jamais son identifiant |
| `pile` | Emplacements dans le code, pour un incident seulement |

Un incident technique est dans ce journal. Une décision métier (qui a publié quoi) est dans `plateforme/v1/journal` ou
`institutions/{id}/journal`.

## 2. Tester un seul module

```bash
node tool/module.mjs recrutement
```

Modules : `connexion`, `etablissements`, `notes`, `facturation`, `pedagogie`, `messagerie`, `listes`, `recrutement`, `technique`. La
commande lance ensemble les tests de l'application et ceux des émulateurs, puis donne un seul total. Il faut Flutter, Node 22 et Java 21.

## 3. Parcours

### Connexion
- Écran `lib/features/auth/screens/login_screen.dart` · route `/`
- Provider `authServiceProvider`, puis `currentUserProvider` dans `lib/features/auth/providers/session_provider.dart`
- Service `lib/services/auth_service.dart` · redirections `lib/core/router/acces.dart`
- Données `users/{uid}` et les appartenances ; règles `firestore.rules`
- Tests `firebase_tests/regles.test.mjs`, `test/unit/routes_test.dart` · reproduire : `node tool/module.mjs connexion`

### Changement d'université
- Écran `lib/features/etablissements/etablissements_screen.dart` · route `/etablissements`
- Provider `contexteProvider`, puis `institutionIdProvider` ; tous les dépôts en dépendent
- Dépôt `lib/features/etablissements/data/depot_etablissement.dart` · action `adhesion.accepter`
- Serveur `functions/src/etablissement/index.ts` · index `members`
- Tests `firebase_tests/plateforme.test.mjs`, `test/widget/plateforme_test.dart` · reproduire : `node tool/module.mjs etablissements`

### Notes et résultats
- Écrans `lib/features/enseignant/notes/saisir_notes_screen.dart` et `lib/features/etudiant/notes/notes_screen.dart`
- Routes `/enseignant/notes/:matiereId` et `/etudiant/notes`
- Providers `notesMatiereProvider`, `mesNotesProvider`, `syntheseProvider`
- Calcul `lib/services/calcul_service.dart` · publication `lib/services/publication_service.dart`
- Dépôt `lib/features/evaluation/data/depot_evaluation.dart`  ; écriture directe, sans fonction, contrôlée par `firestore.rules`
- Tests `test/unit/calcul_test.dart`, `firebase_tests/regles.test.mjs` · reproduire : `node tool/module.mjs notes`

### Facturation institutionnelle
- Écran `lib/features/plateforme/facturation_screen.dart` · routes `/platform/facturation` et `/platform/facturation/:id`
- Actions `paiement.valider`, `facture.avoir`, `devis.creer`, `bon.traiter`
- Serveur `functions/src/facturation/paiements.ts`, `functions/src/facturation/devis.ts`, montants `functions/src/facturation/argent.ts`
- Collections `plateforme/v1/factures`, `paiements`, `contrats` ; écriture par le serveur seulement
- Test `firebase_tests/plateforme.test.mjs` · reproduire : `node tool/module.mjs facturation`

### Offres de vacation
- Écrans `lib/features/recrutement/presentation/offres_etablissement.dart` et `lib/features/recrutement/presentation/offre_enseignant_screen.dart`
- Routes `/scolarite/recrutement` et `/enseignant/opportunites`, onglet choisi par `?vue=offres`
- Providers `listeReseauProvider`, `detailOffreProvider` · dépôt `lib/features/recrutement/data/depot_reseau.dart`
- Actions `recrutement.offre`, `recrutement.publier`, `reseau.offre`, `reseau.repondre`
- Serveur `functions/src/recrutement/offres.ts` · rapprochement `functions/src/recrutement/correspondance.ts`
- Collection `reseau/v1/offres` · index `offres`
- Tests `firebase_tests/recrutement.test.mjs`, `test/widget/recrutement_test.dart` · reproduire : `node tool/module.mjs recrutement`

### Alertes
- Écran `lib/features/notifications/notifications_screen.dart` · route `/notifications`
- Provider `avisProvider` ; ouverture dans le bon espace `lib/features/recrutement/presentation/avis.dart`
- File d'attente `functions/src/noyau/file.ts` · diffusion `functions/src/recrutement/diffusion.ts` · téléphone `functions/src/recrutement/envoi.ts`
- Collections `file_attente` et `reseau/v1/boites/{uid}/notifications` · index `notifications`, `profils`
- Tests `firebase_tests/technique.test.mjs`, `firebase_tests/recrutement_charge.test.mjs` · reproduire : `node tool/module.mjs technique`

**Une alerte manque ?** Dans l'ordre : le module est ouvert chez l'établissement, la personne a activé les alertes, une de ses disciplines
correspond, elle n'a pas exclu l'établissement, puis l'événement dans `file_attente` (`attente`, `fait` ou `echec`). La console montre les
événements en échec et permet de les relancer.

### Discussion de recrutement
- Écran `lib/features/recrutement/presentation/fil_screen.dart` · routes `/enseignant/opportunites/fils/:id` et `/scolarite/recrutement/fils/:id`
- Providers `filProvider`, `etatMessagesProvider`, `detailFilProvider`
- Actions `fil.envoyer`, `fil.proposer`, `fil.verifier`, `fil.confirmer`
- Serveur `functions/src/recrutement/fils.ts` et `functions/src/recrutement/propositions.ts`
- Collections `reseau/v1/fils/{id}` et ses `messages`, `propositions`, `entretiens` · index `fils`
- Test `firebase_tests/recrutement.test.mjs` · reproduire : `node tool/module.mjs recrutement`

La messagerie des cours est séparée : `lib/features/etudiant/chat/chat_room_screen.dart`, `messagesProvider`, `node tool/module.mjs messagerie`.

### CV
- Écran `lib/features/recrutement/presentation/cvs.dart` · route `/enseignant/opportunites/cv`
- Providers `partageProvider`, `accesPartageProvider`
- Actions `cv.deposer`, `cv.partager`, `cv.ouvrir`, `cv.revoquer`
- Serveur `functions/src/recrutement/cv.ts`, liens de courte durée `functions/src/fichiers/billets.ts`
- Fichiers `reseau/cv/{uid}/…`, sans aucun accès direct : `storage.rules` · index `partages`
- Test `firebase_tests/recrutement.test.mjs` · reproduire : `node tool/module.mjs recrutement`

### Examens et heures
- Écran `lib/features/examens/examens_screen.dart` · route `/scolarite/examens`
- Action `examen.enregistrer` · serveur `functions/src/pedagogie/examens.ts` et `functions/src/pedagogie/conflits.ts`
- Tests `firebase_tests/pedagogie.test.mjs`, `test/unit/heures_test.dart` · reproduire : `node tool/module.mjs pedagogie`

## 4. Codes d'erreur

Chaque refus porte un code stable. Sa phrase, en trois langues, est dans `lib/services/refus_backend.dart`. La liste complète, action par
action, est dans [CONTRATS](CONTRATS.md).

| Code | Ce qui s'est passé | Où regarder |
|---|---|---|
| `connexion` | Session absente ou expirée | `lib/services/auth_service.dart` |
| `interdit` | Droit, rôle, campus ou affectation manquant | `functions/src/noyau/index.ts`, `functions/src/droits.json` |
| `second-facteur` | Console sans double authentification | [SUPERADMIN_SETUP](SUPERADMIN_SETUP.md) |
| `lecture-seule` | Contrat échu, espace en lecture seule | `functions/src/facturation/echeances.ts` |
| `introuvable` | Élément supprimé, ou d'un autre établissement | L'identifiant et `institutionId` envoyés |
| `examen-conflit` | Salle, promotion ou surveillant déjà pris | `functions/src/pedagogie/conflits.ts` |
| `offre-close` | Offre retirée, pourvue ou expirée | `functions/src/recrutement/modele.ts` |
| `disponibilite-close` | Fiche retirée ou expirée | `functions/src/recrutement/profil.ts` |
| `reseau-ferme` | Module coupé par la plateforme | Console, « Réseau de vacations » |
| `cv-attente` | Analyse du fichier non terminée ou absente | `functions/src/recrutement/cv.ts` |
| `cv-retire` | Partage révoqué ou expiré | `functions/src/recrutement/cv.ts` |
| `interne` | Incident : utiliser la référence | Section 1 |

## 5. Erreurs fréquentes

| Symptôme | Cause probable |
|---|---|
| Page vide, sans message | Règle refusée ou index manquant : lire la console du navigateur, puis `python3 tool/index_firestore.py` |
| Bon sur émulateur, refusé en ligne | L'émulateur n'exige pas les index composés : vérifier `firestore.indexes.json` |
| Heure décalée | Comparer dans le fuseau de l'établissement : `lib/models/calendrier_model.dart` |
| Action refusée comme inconnue | Fonctions plus anciennes que l'application : comparer la version du journal |
| Démonstration « HTTP 404 » | Les fonctions chargent encore : attendre « All emulators ready » |
