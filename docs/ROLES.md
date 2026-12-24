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
