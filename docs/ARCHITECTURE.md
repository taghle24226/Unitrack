# Architecture

UniTrack sert plusieurs établissements indépendants avec une seule application (Android, iOS, web) et un seul projet Firebase.

```
Application Flutter ──lectures, écritures ordinaires──▶ Firestore / Storage ◀── règles de sécurité
        │                                                      ▲
        └──opérations sensibles──▶ fonction « api » (TypeScript, Admin SDK) ─┘
```

## Qui peut écrire quoi

| Donnée | Écrite par |
|---|---|
| Cours, rendus, notes, absences, messages, planning | L'application, sous le contrôle des règles |
| Rôles, inscriptions, classes, QCM, examens, logo, documents officiels, frais | La fonction `api` seulement |
| Offres, devis, contrats, factures, paiements, journal | La fonction `api` seulement |

Masquer un bouton ne protège rien : chaque droit est revérifié par les règles ou par la fonction, à chaque accès.

## Données

```
users/{uid}                          identité et préférences, sans rôle
institutions/{id}                    nom, calendrier, état, accès, modules, quotas
  members/{uid}                      rôles, statut, campus, droits délégués, dates d'accès
  filieres, structures, modules, matieres, edt, config_calcul
  examens/{id}                       brouillon ou visible, jamais effacé une fois annoncé
  identite/logo                      PNG réduit à 256 points
  classes/{id}                       participants, annonces et commentaires, invitation privée
  cours, devoirs, rendus             avec versions et brouillon de correction
  notes, absences, resultats, publications
  salles/{id}/messages
  inscriptions, candidatures, documents, reclamations
  frais, encaissements, clotures     frais de scolarité, facultatifs
  journal, tickets, acces_support
plateforme/v1/…                      données commerciales du propriétaire
file_attente/{id}                    événements à traiter après une écriture
reseau/v1/…                          UniTrack Connect, séparé des établissements
  profils, disponibilites, offres    profils volontaires et annonces
  equipes/{inst}/…                   fiches reçues et favoris d'un établissement
  candidatures, fils, engagements    réponses, discussions privées, réservations
  cvs, partages                      versions de CV et accès accordés
  boites/{uid}/…                     alertes et état de lecture de chacun
  signalements, assistance           demandes traitées par la plateforme
```

- **Une personne, plusieurs établissements.** L'identité est unique, les appartenances sont indépendantes : enseigner dans A et
  étudier dans B est possible.
- **Mêmes codes sans conflit.** `RSS_L2`, « Salle 12 » ou « Algorithmique » peuvent exister dans A et dans B : chaque document est
  sous son établissement.
- **Fichiers.** Ils sont rangés sous `institutions/{id}/…`. La lecture directe est fermée ; l'application demande un lien de cinq
  minutes, remis après vérification des droits.

## Contexte d'établissement dans l'application

`institutionIdProvider` donne l'établissement actif. Tous les dépôts et providers en dépendent. Au changement :

1. les flux de l'ancien établissement sont fermés ;
2. l'affichage et l'index de recherche sont vidés ;
3. une écriture faite hors ligne garde son chemin d'origine : préparée dans A, elle ne peut arriver que dans A ;
4. si l'accès à A a été retiré entre-temps, le serveur la refuse.

L'appartenance est relue à chaque accès. Retirer un membre prend effet tout de suite, sans attendre la fin de sa session.

## Quatre états séparés

| État | Valeurs |
|---|---|
| Facture | `emise`, `partielle`, `payee`, `annulee` |
| Paiement | déclaré, validé, rejeté |
| Contrat | `enAttente`, `essai`, `actif`, `grace`, `expire`, `resilie` |
| Établissement | `preparation`, `actif`, `suspendu`, `archive` |

Le champ `acces` (`complet`, `lectureSeule`, `aucun`) en est la conséquence. C'est la seule valeur que lisent les règles.

## Fonctions serveur

| Fonction | Rôle |
|---|---|
| `api` | Toutes les opérations sensibles : `{action, donnees}` |
| `fichier` | Remise d'un fichier contre un billet à durée limitée |
| `quotidien` | Rappels, délai de grâce, expiration, à 3 h (Nouakchott) |
| `evenement`, `file` | Traitement immédiat, puis reprise chaque minute des événements différés |
| `membre` | Arrivée, départ ou changement de rôle : accès au réseau mis à jour |
| `paiementEvenement` | Prestataire de paiement **simulé**, actif seulement sur émulateur |

`functions/src` est rangé par métier. Un seul point d'entrée, `api`, vérifie les droits avant toute action.

| Dossier | Contenu |
|---|---|
| `noyau` | Contexte, contrôles des entrées, droits, horaires, incidents, file d'événements, contrats |
| `etablissement`, `scolarite`, `pedagogie`, `fichiers` | Vie d'un établissement |
| `facturation`, `plateforme` | Relation commerciale et console |
| `recrutement` | UniTrack Connect ([RECRUTEMENT](RECRUTEMENT.md)) |

La matrice des droits est dans `droits.json` ; un test vérifie que l'application et le serveur lisent la même.

### Contrat d'une action

Chaque action déclare sa version, ses entrées, son droit d'accès et ce que donne une répétition. La liste est dans
[CONTRATS](CONTRATS.md), produite par `npm --prefix functions run contrats`. Le serveur refuse de démarrer si deux actions portent le même
nom. Un test compare le contrat aux appels de l'application.

### Événements différés

Une écriture métier dépose ses événements dans `file_attente`, dans la **même transaction**. Ils sont traités ensuite par pages bornées,
repris après une panne là où ils en étaient, et abandonnés après six essais dans une file d'échecs visible dans la console. Un envoi en panne
ne fait donc jamais échouer une écriture réussie.

### Incidents

Chaque appel laisse une ligne de journal : référence, module, action, code, durée, lectures. Jamais de contenu. La console affiche les
latences p50 et p95, le taux d'erreurs et les événements en attente. Voir [DEBUG_MAP](DEBUG_MAP.md).

## Code de l'application

```
lib/features/<domaine>/
  domain/        règles pures, sans Firebase ni écran
  application/   providers et cas d'usage
  data/          lectures et écritures Firestore
  presentation/  écrans
```

Un dossier n'existe que s'il sert. `test/unit/architecture_test.dart` vérifie les dépendances entre couches. Les domaines encore à plat
(`etudiant`, `enseignant`, `scolarite`) ont leurs écrans à la racine du dossier et utilisent les dépôts ci-dessus. `unitrack_repository.dart`
et `donnees_providers.dart` ne sont plus que des façades, gardées pour ne pas casser les appels existants.

## Temps

Les instants sont enregistrés en UTC. Les horaires de cours suivent le fuseau de l'établissement (`Africa/Nouakchott` par défaut) :
un cours à 8 h reste à 8 h, même sur un téléphone réglé sur un autre pays. Jours ouvrés, dates des semestres et jours fériés se
règlent dans **Réglages**.

## Anciennes données

Les collections à la racine (application à un seul établissement) restent protégées par leurs anciennes règles jusqu'à la fermeture
décrite dans [MIGRATION](MIGRATION.md).
