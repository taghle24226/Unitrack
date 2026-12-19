# Bilan

UniTrack fonctionne sur Android et iOS avec le même code et de vraies données Firestore. Les 33 problèmes de
[l'audit](AUDIT_INITIAL.md) sont traités ; la connexion Google est masquée en attendant sa configuration.

| | Avant | Après |
|---|---|---|
| Build Android | ❌ | ✅ |
| Build iOS | ✅ | ✅ |
| Analyse | 142 remarques | 64 informations, aucune erreur |
| Tests | 1 test vide | 74 + 43 règles + parcours sur 3 appareils |
| Écrans sur données réelles | Authentification | Tous |
| Règles de sécurité | Aucune | Firestore et Storage |
| CI | Aucune | Écrite, pas encore publiée (voir point 8) |

## Reste à faire

1. **Déployer les règles Firebase** : tant que ce n'est pas fait, la base n'est pas protégée par ce dépôt.
2. **Vérifier le projet Firebase** : un essai de lecture anonyme a reçu une erreur 403 au niveau du service. Firestore est
   peut-être désactivé dans la console.
3. Créer le premier compte scolarité et relire les anciens comptes du personnel (voir le [README](../README.md)).
4. Enregistrer les identifiants définitifs Android et iOS dans Firebase.
5. Signer pour iPhone et pour le Play Store ([iOS](IOS_SETUP.md), [Android](ANDROID_SETUP.md)).
6. Compléter les traductions arabe et anglaise, encore partielles.
7. Migrer vers `material_ui` quand les plugins suivront : c'est l'origine des 64 informations de l'analyse.
8. **Publier la CI** : GitHub a refusé `.github/workflows/ci.yml` car le jeton utilisé n'a pas la permission `workflow`. Le
   fichier attend sur la branche locale `ci/github-actions`.
