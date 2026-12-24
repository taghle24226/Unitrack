# Avancement

État au 24 décembre 2026. Tout est vérifié sur émulateurs, avec des comptes fictifs. **Rien n'est déployé, aucune donnée réelle n'a été
lue ni modifiée, aucun paiement réel n'a eu lieu.**

✅ fait et testé · ⚠️ fait, avec une limite · ❌ non fait

## Ce qui fonctionne

| Domaine | État | Détail et preuve |
|---|---|---|
| Corrections de l'existant | ✅ | Fuseau et jours par établissement, agenda `.ics`, semestres, seuils, rappels |
| Recherche dans les cours | ⚠️ | 54 questions nouvelles : 18 réponses justes sur 18, mais 8 questions sans réponse sur 36 reçoivent un passage voisin ([IA](IA.md)) |
| Séparation des établissements | ✅ | 29 collections essayées de A vers B, fichiers, recherche, hors ligne |
| Migration de l'ancienne base | ✅ | Simulée, rejouée deux fois, restaurée. Jamais lancée sur le vrai projet ([MIGRATION](MIGRATION.md)) |
| Console du propriétaire | ✅ | Six groupes, second facteur, journal, équipe limitée ([SUPERADMIN_SETUP](SUPERADMIN_SETUP.md)) |
| Offres, devis, contrats, factures | ✅ | Virement validé à la main et bon de commande ([BILLING](BILLING.md)) |
| Retard, grâce, lecture seule, continuité | ✅ | Horloge simulée ; seuls les responsables sont prévenus |
| Rôles et droits | ✅ | Sept rôles, délégation, limite à un campus ([ROLES](ROLES.md)) |
| Scolarité | ✅ | Candidatures, import, inscriptions, certificats vérifiables, réclamations |
| Pédagogie | ✅ | Plannings, **examens et rattrapages**, **charge des enseignants**, modules, crédits, barème |
| Résultats | ⚠️ | Publication versionnée et **procès-verbal PDF**. Voir « Jury » plus bas |
| Classes | ✅ | Cinq onglets, code, QR, QCM, copies versionnées, report au carnet |
| Frais de scolarité | ✅ | Facultatifs, éteints par défaut, hors des revenus d'UniTrack |
| Identité | ✅ | **Logo** dans le menu, le choix d'établissement et les PDF |
| Design Glass | ✅ | Même système partout ; français, arabe, anglais ; clair et sombre |

Chiffres et commandes : [TEST_REPORT](TEST_REPORT.md). Parcours par appareil : [QA_MATRIX](QA_MATRIX.md).

## Ce qui est simulé

- **Prestataire de paiement** : un simulateur signé sert aux tests. Il est absent hors des émulateurs.
- **Emails** : code, invitation et rappel sont enregistrés dans la console. Vous les transmettez vous-même.
- **SMS du second facteur** : code lu dans l'émulateur.
- **Temps** : l'action « Avancer l'horloge » n'existe que sur émulateur.
- **Tarifs** : ceux de la démonstration sont inventés.

## Ce qui manque

| Sujet | Pourquoi |
|---|---|
| **Jury** | L'application imprime les résultats publiés. Elle ne connaît ni compensation, ni rachat, ni exclusion : il faut le règlement validé de chaque établissement |
| Bankily, Masrvi, Sedad, carte | Aucun contrat marchand, ni documentation vérifiée |
| Changer soi-même de téléphone de sécurité | Passe par la console Firebase |
| Examen pendant un cours | Les conflits sont cherchés entre examens, pas avec l'emploi du temps habituel, souvent suspendu en période d'examens |
| Charge contractuelle des enseignants | L'écran compte les heures de la semaine type. Il ne connaît ni les obligations de service, ni les heures supplémentaires |
| Connexion Google, notifications push | Identifiants absents |
| Jamais essayé | Téléphones réels, lecteurs d'écran, QR par l'appareil photo, fenêtres de partage et de fichiers du système |

## Accès externes nécessaires

1. Projet Firebase au forfait **Blaze**, avec **Identity Platform** et la validation par SMS.
2. Service d'envoi d'emails et domaine vérifié.
3. Clé **APNs** et compte développeur **Apple** ; compte **Google Play** et clé de signature Android.
4. Nom de domaine pour la version web.
5. Contrat marchand, seulement si vous voulez un paiement en ligne.

## Avant le premier contrat payant

- [ ] Déployer règles, index et fonctions après une sauvegarde, puis refaire les tests de séparation sur un projet de recette.
- [ ] Créer votre accès propriétaire avec un second facteur, et prévoir une procédure en cas de perte du téléphone.
- [ ] Choisir vos tarifs en MRU, et saisir l'identité et le compte bancaire de votre société.
- [ ] Faire valider par un comptable et un juriste : factures, taxes, conditions du contrat, délais, clause de continuité.
- [ ] Faire valider la protection des données personnelles : accord avec chaque établissement, durée de conservation, pays d'hébergement.
- [ ] Programmer des sauvegardes et **essayer une restauration**.
- [ ] Activer l'alerte de budget et la surveillance des erreurs.
- [ ] Essayer sur de vrais téléphones, dont un Android modeste.
- [ ] Faire relire l'arabe et l'anglais.
- [ ] Mener un pilote gratuit d'un semestre avec un établissement volontaire.

## Publication du code

Branche `feat/plateforme-etablissements`. Les contrôles GitHub tournent à chaque envoi. L'intégration dans `main` passe par une demande de
fusion, qui demande votre connexion à GitHub.

## Prochaine action

Créer un **deuxième projet Firebase, réservé aux essais**, y déployer règles et fonctions, puis y refaire la visite de
[DEMO](DEMO.md). Le projet réel n'est concerné qu'ensuite, avec votre accord.
