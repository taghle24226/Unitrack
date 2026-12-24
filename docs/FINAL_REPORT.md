# Bilan

UniTrack fonctionne sur Android, iOS et le web avec le même code et de vraies données Firestore. Les versions bureau
macOS, Windows et Linux ont été retirées. Les 33 problèmes de
[l'audit](AUDIT_INITIAL.md) sont traités ; la connexion Google est masquée en attendant sa configuration.

| | Avant | Après |
|---|---|---|
| Build Android | ❌ | ✅ |
| Build iOS | ✅ | ✅ |
| Analyse | 142 remarques | 65 informations, aucune erreur |
| Tests | 1 test vide | 75 + 43 règles + parcours sur 3 appareils + web à la main |
| Web | Jamais compilé | ✅ build et parcours principaux vérifiés ([WEB_SETUP](WEB_SETUP.md)) |
| Écrans sur données réelles | Authentification | Tous |
| Règles de sécurité | Aucune | Firestore et Storage |
| CI | Aucune | [GitHub Actions, 5 contrôles réussis dont le web](https://github.com/taghle24226/Unitrack/actions/runs/50924236908) |

## Session du 24 décembre 2026

Refonte Glass, règles métier corrigées, résultats versionnés, vue Aujourd'hui, export calendrier, rappels, recherche dans les
cours et assistant cité. Détails : [corrections](BUGS_FIXED.md), [tests](TEST_REPORT.md), [matrice](QA_MATRIX.md),
[migration](MIGRATION.md), [IA](IA.md), [captures](captures/README.md).

## Reste à faire

1. **Déployer les règles Firebase** : tant que ce n'est pas fait, la base n'est pas protégée par ce dépôt.
2. **Vérifier le projet Firebase** : un essai de lecture anonyme a reçu une erreur 403 au niveau du service. Firestore est
   peut-être désactivé dans la console.
3. Créer le premier compte scolarité et relire les anciens comptes du personnel (voir le [README](../README.md)).
4. Enregistrer les identifiants définitifs Android et iOS dans Firebase.
5. Signer pour iPhone et pour le Play Store ([iOS](IOS_SETUP.md), [Android](ANDROID_SETUP.md)).
6. Faire relire les traductions arabe et anglaise, désormais complètes, par des locuteurs.
7. **Mettre le web en ligne** : déclarer l'application web dans Firebase, puis `firebase deploy --only hosting`
   ([WEB_SETUP](WEB_SETUP.md)).
8. Migrer vers `material_ui` quand les plugins suivront : c'est l'origine des 65 informations de l'analyse.
