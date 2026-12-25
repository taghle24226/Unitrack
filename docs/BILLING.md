# Contrats et facturation

UniTrack est vendu **aux établissements seulement**. Les étudiants et les enseignants ne paient rien, ne voient aucun tarif, et
aucune commission n'est prise sur les frais de scolarité.

## Parcours d'achat

1. L'établissement ouvre `/offres` : trois offres décrites, **sans prix**. Il demande un devis, une démonstration ou un essai.
2. Il confirme son adresse avec un code, puis suit son dossier par un lien personnel.
3. Vous établissez le devis dans la console. Le serveur calcule le prix selon l'effectif et les services.
4. Il accepte : le prix, les quotas et les conditions sont figés dans le contrat, et la facture est émise.
5. L'espace s'ouvre selon le contrat : **au règlement complet**, ou **sur bon de commande** validé (établissement public).
6. Le premier responsable reçoit une invitation valable 14 jours.

L'espace n'est créé qu'une fois, même si le même règlement est validé deux fois.

## Offres

Essentiel, Pro et Entreprise sont des modèles modifiables. **Aucun tarif réel n'est fourni** : ceux de la démonstration sont fictifs.

- Forfait par tranche d'étudiants, en MRU par défaut. Une tranche sans prix passe « sur devis ».
- Durée de 12 mois par défaut, réglable de 1 à 60.
- Modifier une offre crée une nouvelle version. Les contrats signés gardent leur prix.
- Un étudiant compte une fois par établissement, même inscrit dans plusieurs classes. Le quota est affiché avant un import. Au-delà,
  l'inscription est refusée, sauf si le contrat autorise le dépassement.

## Montants

Des entiers, dans la plus petite unité comptable : 1 234,50 MRU s'écrit `123450`. Aucun calcul à virgule.
Les devises ne sont **jamais additionnées** entre elles.

| Indicateur | Définition |
|---|---|
| Facturé | Total des factures émises pendant la période, avant avoirs |
| Encaissé | Paiements **validés** pendant la période |
| Reste à recevoir | Solde des factures ouvertes, avoirs, paiements et remboursements déduits, toutes périodes |
| Remboursé | Remboursements enregistrés pendant la période |
| Revenu mensuel des contrats | Montant ÷ durée, contrats actifs ou en grâce |

Chaque indicateur s'ouvre sur la liste des pièces qui le composent. Un essai, une facture non réglée ou un virement déclaré ne sont jamais un encaissement. Les frais de scolarité non plus.

## Paiements

| Moyen | État |
|---|---|
| Virement bancaire, validé à la main | ✅ Fonctionne |
| Bon de commande | ✅ Fonctionne ; n'enregistre aucun encaissement |
| Prestataire simulé | 🧪 Tests automatiques, sur émulateur uniquement |
| Bankily, Masrvi, Sedad, carte | ❌ Non connectés : aucun contrat marchand ni documentation vérifiée |

- Un justificatif reste une déclaration : seule votre validation, après contrôle du relevé, compte comme paiement.
- La même référence bancaire est refusée deux fois. Une devise différente est refusée.
- Paiement partiel, trop-perçu, rejet motivé, avoir et remboursement sont gérés, avec reçu et historique.
- Les numéros de facture se suivent sans trou, même en cas d'émissions simultanées.
- Aucune donnée de carte n'est demandée ni conservée.

Pour brancher un vrai prestataire, il faut écrire une classe `PaymentProvider` (`functions/src/facturation/prestataire.ts`) qui vérifie la
signature. Le reste existe : concordance de l'établissement, de la facture, de la devise, du montant et du bénéficiaire, et
traitement unique d'un événement répété ou arrivé dans le désordre.

## Échéance et retard

| Moment | Effet |
|---|---|
| 30 jours avant | Rappel, et facture de renouvellement si le contrat le prévoit |
| Échéance | Délai de grâce (15 jours par défaut, réglable) : accès complet |
| Après la grâce, clause « continuité » | **Accès complet conservé** ; vous décidez |
| Après la grâce, clause « lecture seule » | Consultation et export seulement |
| Règlement | Réouverture, sans perte |

Seuls les responsables administratifs sont prévenus. **Rien n'est effacé pour impayé**, et le responsable garde toujours l'accès à sa
facture et à l'export.

## Documents

Devis, factures, avoirs et reçus sortent en PDF, avec la mention « Démonstration » sur émulateur. UniTrack n'ajoute **ni taxe, ni
pénalité, ni mention légale** : elles se saisissent dans **Paramètres et audit**, une fois validées par votre comptable.

## Messages

Aucun service d'envoi n'est branché. Les messages (code, invitation, rappel) sont enregistrés dans la console : vous les
transmettez, puis vous les marquez comme transmis.

## Frais de scolarité

Module **séparé, facultatif et désactivé par défaut**. L'établissement y suit ses échéanciers, bourses, encaissements et clôtures.
L'argent ne passe jamais par UniTrack et n'apparaît jamais dans vos revenus.
