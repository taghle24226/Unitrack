# Migration et retour arrière

Rien n'a été déployé. Tout ce qui suit a été essayé sur les émulateurs Firebase locaux, avec des comptes fictifs.

## Ce qui change dans les données

| Donnée | Avant | Maintenant | Anciennes versions de l'application |
|---|---|---|---|
| Note | `notes/{matière}_{étudiant}` | `notes/{matière}_{étudiant}_{année}` + champ `anneeUniv` | Lues et écrites comme avant |
| Résultat | `resultats/{année}_{semestre}_{étudiant}` | Même document, avec `version` et `publicationId` | Lisent les nouveaux résultats, peuvent encore créer un premier résultat, **ne peuvent plus en remplacer un** |
| Publication | Aucune trace | `publications/{année}_{semestre}_{promo}` et ses versions | Ignorent cette collection |
| Rendu | Heure de l'appareil | Heure du serveur, `horodatage: 'serveur'`, plus `deposeLocalAt` | Déposent encore, sans la mention « serveur » |
| Absence | Date complète dans l'identifiant | Inchangé | Inchangé |

Aucun champ n'est supprimé ni renommé.

## Notes sans année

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

## Ordre de mise en service

1. Sauvegarder Firestore et les règles actuelles.
2. Déployer les règles : `firebase deploy --only firestore:rules,storage`. Elles acceptent l'ancienne et la nouvelle application.
3. Installer la nouvelle version chez la scolarité et les enseignants.
4. Puis chez les étudiants.

La nouvelle application **ne peut pas publier de résultats avec les anciennes règles**. Les règles passent donc en premier.
Un étudiant resté sur l'ancienne version ne voit pas une note datée : d'où l'intérêt de le mettre à jour sans tarder.

## Publication et rectification

1. Le dossier passe à l'état `preparation`, réservé à un agent. Un second agent est refusé.
2. Les résultats sont déposés par lots dans la version en préparation, invisibles des étudiants.
3. La validation rend le lot visible et ajoute l'heure du serveur.

Une coupure laisse le dossier en `preparation` : l'écran le signale et propose de reprendre. Remplacer une version visible
demande un motif. L'ancienne version reste dans l'historique, avec auteur, motif et heure. Essai : 401 résultats, panne entre
deux lots, reprise, deux agents simultanés.

## Retour arrière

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
