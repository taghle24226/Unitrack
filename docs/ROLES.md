# Rôles et droits

Deux autorités différentes : le **propriétaire de la plateforme** gère ses clients, la **direction** gère son établissement.
Aucune ne donne les droits de l'autre.

## Dans un établissement

| Droit | Administrateur | Direction | Scolarité | Pédagogie | Finances | Enseignant | Étudiant |
|---|---|---|---|---|---|---|---|
| Réglages, calendrier, logo (`parametres.gerer`) | ✅ | | | | | | |
| Inviter, changer les rôles (`membres.gerer`) | ✅ | | | | | | |
| Valider une demande d'accès (`membres.valider`) | ✅ ¹ | | ✅ | | | | |
| Campus, formations, matières, plannings, examens, charge (`structure.gerer`) | ✅ | | ✅ | ✅ | | | |
| Voir les étudiants (`etudiants.lire`) | ✅ | ✅ | ✅ | ✅ | ✅ | | |
| Inscrire, transférer (`etudiants.gerer`) | ✅ | | ✅ | | | | |
| Candidatures (`admissions.gerer`) | ✅ | | ✅ | | | | |
| Classes (`classes.gerer`) | ✅ | | ✅ | ✅ | | | |
| Certificats, attestations (`documents.emettre`) | ✅ | | ✅ | | | | |
| **Publier les résultats** (`resultats.publier`) | | | ✅ | | | | |
| Réclamations (`reclamations.traiter`) | | ✅ | ✅ | ✅ | | | dépôt |
| Statistiques (`rapports.lire`) | ✅ | ✅ | ✅ | ✅ | ✅ | | |
| Voir les frais (`finances.lire`) | | ✅ | | | ✅ | | |
| Encaisser, clôturer (`finances.gerer`) | | | | | ✅ | | |
| Contrat UniTrack et ses factures (`abonnement.gerer`) | ✅ | | | | | | |
| Assistance UniTrack (`assistance.gerer`) | ✅ | | | | | | |
| Exporter (`export.lire`) | ✅ | ✅ | ✅ | | | | |
| Cours, notes, appel de **ses** matières et classes | | | | | | ✅ | |
| Rejoindre une classe, rendre, consulter | | | | | | | ✅ |

¹ Inclus dans la gestion des membres.

### Recrutement de vacataires

| Droit | Recruteur | Administrateur |
|---|---|---|
| Voir les enseignants disponibles (`recrutement.consulter`) | ✅ | |
| Publier une offre (`recrutement.publier`) | ✅ | |
| Contacter, discuter, proposer des horaires (`recrutement.repondre`) | ✅ | |
| Ouvrir un CV partagé dans **ses** discussions (`recrutement.cv`) | ✅ | |
| Clôturer une offre (`recrutement.cloturer`) | ✅ | |
| Choisir qui suit une discussion, valider un vacataire (`recrutement.affecter`) | | ✅ |

- Chacun de ces droits peut aussi être délégué à un agent de la scolarité, un par un, et limité à son campus.
- Un recruteur ne voit que les discussions où il est affecté. L'administrateur en choisit le recruteur sans en lire le contenu.
- Un compte étudiant ne recrute jamais, même s'il a un autre rôle.
- L'espace **Opportunités** ne dépend d'aucun rôle à demander : il est ouvert à qui enseigne dans un établissement.
- Le propriétaire de la plateforme ne lit ni CV, ni message, ni offre. Il voit des totaux et l'état technique.

- Une personne peut cumuler plusieurs rôles.
- Un droit peut être **délégué** à une personne, et limité à un ou plusieurs campus.
- Une appartenance peut avoir une date de début et de fin.
- Personne ne peut s'attribuer un rôle : ils ne s'écrivent que par le serveur.
- **Étudiants et enseignants ne voient aucun prix, contrat, facture ou retard de paiement.**

Source unique : `functions/src/droits.json`.

## Sur la plateforme

| Permission | Donne accès à |
|---|---|
| `proprietaire` | Tout, dont l'équipe et l'identité de la société |
| `etablissements` | Fiches clients, activation, suspension, messages à transmettre |
| `offres` | Tarifs et versions |
| `facturation` | Demandes, devis, contrats, factures, paiements |
| `assistance` | Tickets, annonces, demandes d'accès temporaire |
| `audit` | Journal des opérations |

La double authentification est exigée pour tous. Les actions sensibles redemandent le mot de passe.

**Le propriétaire ne lit pas** les notes, les messages, les copies ni les dossiers d'étudiants. Un accès d'assistance se demande avec
un motif, l'établissement l'accorde ou non, il expire, et il ne montre que des volumes et des réglages.
