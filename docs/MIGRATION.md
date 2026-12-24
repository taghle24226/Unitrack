# Migration et retour arrière

Rien n'a été déployé. Tout ce qui suit a été essayé sur les émulateurs Firebase locaux, avec des comptes fictifs.

1. [Vers plusieurs établissements](#1-vers-plusieurs-établissements) : copie des anciennes données dans un établissement pilote.
2. [Notes datées et résultats versionnés](#2-notes-datées-et-résultats-versionnés) : changement précédent, toujours valable.

## 1. Vers plusieurs établissements

L'ancienne application rangeait tout à la racine, pour une seule école. La commande copie ces données vers **un** établissement que
vous choisissez. Elle **refuse tout projet réel** : elle ne marche que sur les émulateurs.

L'établissement pilote doit déjà exister et être ouvert. Émulateurs démarrés, depuis `functions/` :

```bash
export FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 FIREBASE_STORAGE_EMULATOR_HOST=127.0.0.1:9199
```

```bash
node scripts/migration.mjs inventaire --projet unitrack-2026
```

```bash
node scripts/migration.mjs simuler --projet unitrack-2026 --institution <ID>
```

```bash
node scripts/migration.mjs appliquer --projet unitrack-2026 --institution <ID> --sauvegarde <dossier>
```

```bash
node scripts/migration.mjs verifier --projet unitrack-2026 --institution <ID>
```

| Commande | Effet |
|---|---|
| `inventaire` | Compte les anciennes données et fichiers. N'écrit rien |
| `simuler` | Montre chaque correspondance, le quota et les cas ambigus. N'écrit rien |
| `appliquer` | Écrit d'abord une sauvegarde contrôlée (SHA-256), puis copie. Reprend après une coupure, sans doublon |
| `verifier` | Compare volumes et totaux, et l'empreinte de chaque fichier |
| `annuler` | Retire les copies intactes. Garde celles modifiées depuis |
| `restaurer --sauvegarde <dossier>` | Remet les données d'origine. Refuse une sauvegarde altérée |
| `fermer` / `rouvrir` | Ferme ou rouvre les anciens accès à la racine |

| Avant | Après |
|---|---|
| `utilisateurs/{uid}` | `users/{uid}` (identité) et `institutions/{id}/members/{uid}` (rôle) |
| `modules`, `matieres`, `edt`, `cours`, `notes`… | `institutions/{id}/…` |
| `config_calcul/defaut` | `institutions/{id}/config_calcul/defaut` |
| Fichiers `cours/…`, `rendus/…` | `institutions/{id}/cours/…`, adresses mises à jour dans les documents |

**Cas laissés à une personne.** Une note sans année certaine ou une référence cassée n'est pas devinée : elle est rangée à part.
Un compte scolarité sans validation explicite arrive **en attente** : aucun droit de direction n'est supposé.

**Transition.** Les originaux ne sont ni modifiés ni supprimés. Tant que `fermer` n'est pas lancé, un ancien client continue
d'écrire à la racine ; relancer `appliquer` reprend ces ajouts et signale les conflits. `fermer` est réversible.

**Pour la production**, il faudra une décision à part : sauvegarde complète (`gcloud firestore export`), essai sur une copie du
projet, et retrait volontaire du verrou « émulateurs seulement ». Rien de cela n'est fait.

## 2. Notes datées et résultats versionnés

Ces commandes et cet ordre concernent l'ancienne application à un seul établissement.

### Ce qui change dans les données

| Donnée | Avant | Maintenant | Anciennes versions de l'application |
|---|---|---|---|
| Note | `notes/{matière}_{étudiant}` | `notes/{matière}_{étudiant}_{année}` + champ `anneeUniv` | Lues et écrites comme avant |
| Résultat | `resultats/{année}_{semestre}_{étudiant}` | Même document, avec `version` et `publicationId` | Lisent les nouveaux résultats, peuvent encore créer un premier résultat, **ne peuvent plus en remplacer un** |
| Publication | Aucune trace | `publications/{année}_{semestre}_{promo}` et ses versions | Ignorent cette collection |
| Rendu | Heure de l'appareil | Heure du serveur, `horodatage: 'serveur'`, plus `deposeLocalAt` | Déposent encore, sans la mention « serveur » |
| Absence | Date complète dans l'identifiant | Inchangé | Inchangé |

Aucun champ n'est supprimé ni renommé.

### Notes sans année

L'application ne demande aucune migration : elle lit les deux formats et date chaque note à sa prochaine saisie.
Une ancienne note n'est rattachée à une année que si tout concorde : dernière modification pendant cette année, et matière
absente de tout résultat publié une autre année. Sinon elle est **signalée et jamais comptée**. L'enseignant la ressaisit.

Pour dater les notes d'un coup, `firebase_tests/migration_notes.mjs` copie sans jamais modifier l'original. Il refuse tout autre
hôte que `localhost`.

```bash
cd firebase_tests && node migration_notes.mjs simuler
```

```bash
cd firebase_tests && node migration_notes.mjs appliquer
```

```bash
cd firebase_tests && node migration_notes.mjs annuler <sauvegarde.json>
```

- `simuler` affiche ce qui serait copié, déjà fait ou ambigu, et n'écrit rien.
- `appliquer` écrit d'abord la sauvegarde, puis les copies.
- `annuler` retire les copies restées intactes. Une copie modifiée depuis contient une vraie saisie : elle est conservée.

Passer ce script sur la production serait une décision à part, après une sauvegarde complète
(`gcloud firestore export`) et une simulation relue par la scolarité.

### Ordre de mise en service

1. Sauvegarder Firestore et les règles actuelles.
2. Déployer les règles : `firebase deploy --only firestore:rules,storage`. Elles acceptent l'ancienne et la nouvelle application.
3. Installer la nouvelle version chez la scolarité et les enseignants.
4. Puis chez les étudiants.

La nouvelle application **ne peut pas publier de résultats avec les anciennes règles**. Les règles passent donc en premier.
Un étudiant resté sur l'ancienne version ne voit pas une note datée : d'où l'intérêt de le mettre à jour sans tarder.

### Publication et rectification

1. Le dossier passe à l'état `preparation`, réservé à un agent. Un second agent est refusé.
2. Les résultats sont déposés par lots dans la version en préparation, invisibles des étudiants.
3. La validation rend le lot visible et ajoute l'heure du serveur.

Une coupure laisse le dossier en `preparation` : l'écran le signale et propose de reprendre. Remplacer une version visible
demande un motif. L'ancienne version reste dans l'historique, avec auteur, motif et heure. Essai : 401 résultats, panne entre
deux lots, reprise, deux agents simultanés.

### Retour arrière

- **Application** : réinstaller la version précédente. Elle lit les résultats publiés ; les notes saisies depuis portent une année
  et ne lui sont pas visibles. Les originaux copiés par la migration, eux, n'ont pas bougé.
- **Règles** : redéployer le fichier sauvegardé. Les anciennes règles autorisent de nouveau le remplacement silencieux d'un
  résultat, et bloquent la publication depuis la nouvelle application.
- **Données** : `annuler` pour la migration ; aucune action pour `publications`, ignorée par l'ancienne version.

## Réglages du barème sans effet

`seuilModule`, `creditsMinSemestre` et `tauxAbsenceMax` existent dans `config_calcul`, mais aucun calcul ne s'en sert.
L'écran du barème les affiche à part, comme non appliqués. Leur donner un effet (compensation, exclusion, admission)
demande un règlement validé par l'établissement.

## Convention de retard

- Un rendu reçu **à l'instant exact** de l'échéance est à l'heure ; après, il est en retard.
- Seule l'heure du serveur fait foi. Un dépôt hors connexion reste « en attente d'envoi », avec l'heure de l'appareil donnée à
  titre indicatif : c'est la réception qui compte.
- Le retard est une information. Aucune pénalité n'est appliquée.
