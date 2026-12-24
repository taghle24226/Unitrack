# Ouvrir la console du propriétaire

La console est à l'adresse **`/platform`**. Il n'existe ni inscription publique, ni compte par défaut, ni mot de passe dans le dépôt.

## Sur votre Mac, avec des données fictives

1. Démarrez les émulateurs et la démonstration : voir [DEMO](DEMO.md).
2. Ouvrez `http://localhost:5050/platform`.
3. Connectez-vous avec `proprietaire@unitrack.test`, mot de passe `demo1234`.
4. L'application demande un code. Affichez-le :

```bash
cd firebase_tests && npm run code
```

Ce compte n'existe que dans l'émulateur.

## Plus tard, sur le vrai projet

⚠️ **Rien de ceci n'a été exécuté.** Ces étapes demandent votre accord et vos accès.

1. Dans la console Firebase, passez au forfait Blaze (exigé par les fonctions) et activez Identity Platform avec la validation par SMS.
2. Déployez règles et fonctions après une sauvegarde : voir [MIGRATION](MIGRATION.md).
3. Créez votre compte dans l'application, puis **validez votre adresse email**. Notez son UID dans Firebase → Authentication.
4. Connectez l'outil Google sur votre Mac :

```bash
gcloud auth application-default login
```

5. Simulez. Cette commande **n'écrit rien** :

```bash
cd functions && node scripts/proprietaire.mjs --projet unitrack-2026 --uid <UID> --telephone +222XXXXXXXX
```

6. Vérifiez le projet, l'email et le téléphone affichés, puis relancez avec `--appliquer --confirmer "unitrack-2026/<UID>"`.

La commande refuse : un compte inconnu, un email non vérifié, un second propriétaire, ou le remplacement d'un second facteur.

## Protections

- **Double authentification** exigée par le serveur et par les règles, pas seulement par l'écran.
- **Mot de passe redemandé** pour les actions sensibles : valider un paiement, suspendre, changer l'équipe, rembourser.
- **Journal** de chaque opération : lisible, jamais modifiable depuis l'application.
- **Équipe** : donnez des permissions limitées à vos collaborateurs ([ROLES](ROLES.md)). Chacun a besoin de son second facteur.

## Les six groupes

| Groupe | Ce que vous y faites |
|---|---|
| Vue générale | Clients actifs, essais, échéances, factures, montants par devise. Un clic ouvre le détail |
| Établissements | Fiches, consommation, invitation du responsable, suspension motivée, réactivation, archivage |
| Offres et contrats | Tarifs versionnés, demandes reçues, devis |
| Facturation | Factures, virements à vérifier, avoirs, remboursements, relances, export CSV |
| Assistance | Tickets, annonces, demandes d'accès temporaire |
| Paramètres et audit | Votre société, votre équipe, messages à transmettre, journal |

## Limites connues

- **iPhone réel** : le SMS passe par une vérification d'Apple ou de Google. Il faut une clé APNs dans Firebase ; l'essai n'a été fait que
  sur simulateur et émulateur Auth. Sur ordinateur, utilisez la version web.
- Aucun écran ne permet de changer soi-même de téléphone. En cas de perte, il faut passer par la console Firebase.
