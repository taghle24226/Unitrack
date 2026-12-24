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
| `paiementEvenement` | Prestataire de paiement **simulé**, actif seulement sur émulateur |

`functions/src` : `noyau` (contexte, contrôles, journal), `argent`, `facturation`, `activation`, `prestataire`, `plateforme`,
`etablissement`, `examens`, `inscriptions`, `classes`, `scolarite`, `fichiers`. La matrice des droits est dans `droits.json` ; un test vérifie
que l'application et le serveur lisent la même.

## Temps

Les instants sont enregistrés en UTC. Les horaires de cours suivent le fuseau de l'établissement (`Africa/Nouakchott` par défaut) :
un cours à 8 h reste à 8 h, même sur un téléphone réglé sur un autre pays. Jours ouvrés, dates des semestres et jours fériés se
règlent dans **Réglages**.

## Anciennes données

Les collections à la racine (application à un seul établissement) restent protégées par leurs anciennes règles jusqu'à la fermeture
décrite dans [MIGRATION](MIGRATION.md).
