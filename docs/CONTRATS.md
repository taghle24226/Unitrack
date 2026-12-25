# Contrats des actions

Produit par `npm --prefix functions run contrats` ; ne pas modifier à la main.

Toutes passent par la fonction `api` : `{ action, donnees, reference?, version? }`.
La réponse porte `_ref`, l'erreur `details.reference`. Un champ suivi de « ? » est
facultatif. Erreurs communes à toutes : `connexion`, `interdit`, `invalide`,
`lecture-seule`, `espace-ferme`, `reconnexion`, `version`, `interne`.

| Action | v | Accès | Entrée | Second envoi | Erreurs propres | Source |
|---|---|---|---|---|---|---|
| `abonnement.consulter` | 1 | établissement : abonnement.gerer ; ouverte même suspendu | – | ne modifie rien | – | `etablissement/index.ts` |
| `abonnement.payer` | 1 | établissement : abonnement.gerer ; ouverte même suspendu | factureId : texte, montant : montant, devise : texte, reference : texte, justificatif : objet? | refusé | devise, facture-close, introuvable, reference | `facturation/paiements.ts` |
| `adhesion.accepter` | 1 | connecte | jeton : texte | même état | invitation, invitation-autre, invitation-expiree, membre-suspendu | `etablissement/index.ts` |
| `adhesion.demander` | 1 | connecte | role : texte?, filiere : texte?, niveau : texte?, code : texte | même état | code-etablissement, deja-membre, membre-suspendu, promotion | `etablissement/index.ts` |
| `adhesion.quitter` | 1 | connecte | – | même état | responsable | `etablissement/index.ts` |
| `bon.traiter` | 1 | équipe UniTrack : facturation ; connexion récente | accepte : booleen?, motif : texte?, contratId : texte | refusé | bon-clos, introuvable | `facturation/devis.ts` |
| `candidature.statuer` | 1 | établissement : admissions.gerer | decision : texte, motif : texte?, candidatureId : texte | refusé | candidature-close | `scolarite/index.ts` |
| `carnet.reporter` | 1 | établissement : classes.enseigner | matiereId : texte, champ : texte, devoirs : textes?, simulation : booleen? | même état | devoirs, volume | `pedagogie/classes.ts` |
| `charge.contrat` | 1 | établissement : structure.gerer | uid : texte, statut : texte, heures : entier?, periode : texte? | même état | enseignant | `pedagogie/heures.ts` |
| `classe.archiver` | 1 | établissement : classes.gerer ou classes.enseigner | archivee : booleen?, classeId : texte | même état | introuvable | `pedagogie/classes.ts` |
| `classe.code` | 1 | établissement : classes.gerer ou classes.enseigner | operation : texte, jours : entier?, classeId : texte | nouvel élément | classe-archivee, introuvable | `pedagogie/classes.ts` |
| `classe.coenseignant` | 1 | établissement : classes.gerer ou classes.enseigner | uid : texte, ajouter : booleen?, classeId : texte | même état | classe-archivee, dernier-enseignant, enseignant, introuvable | `pedagogie/classes.ts` |
| `classe.creer` | 1 | établissement : classes.gerer ou classes.enseigner | matiereId : texte, enseignants : textes?, nom : texte, approbation : booleen?, reservePromo : booleen?, groupes : textes? | nouvel élément | enseignant, introuvable | `pedagogie/classes.ts` |
| `classe.modifier` | 1 | établissement : classes.gerer ou classes.enseigner | classeId : texte, nom : texte, ouverte : booleen?, approbation : booleen?, reservePromo : booleen?, groupes : textes? | même état | classe-archivee, introuvable | `pedagogie/classes.ts` |
| `classe.participant` | 1 | établissement : classes.gerer ou classes.enseigner | operation : texte, uids : textes?, uid : texte?, classeId : texte, groupe : texte? | même état | classe-archivee, demande, etudiant, groupe, introuvable, invalide | `pedagogie/classes.ts` |
| `classe.rejoindre` | 1 | établissement : classes.rejoindre | code : texte | même état | classe-archivee, classe-exclu, classe-fermee, classe-promo, classes-max, code-classe, introuvable | `pedagogie/classes.ts` |
| `contrat.renouveler` | 1 | équipe UniTrack : facturation | contratId : texte | même état | introuvable, resilie | `facturation/contrats.ts` |
| `contrat.resilier` | 1 | équipe UniTrack : facturation ; connexion récente | motif : texte, contratId : texte | refusé | introuvable, resilie | `facturation/contrats.ts` |
| `devis.creer` | 1 | équipe UniTrack : facturation | demandeId : texte, offreId : texte, etudiants : entier?, modules : textes?, validiteJours : entier?, retard : texte?, demarrage : texte?, depassementAutorise : booleen?, conditions : texte?, echeanceJours : entier?, lignes : objets? | nouvel élément | contact, introuvable, montant, offre, option, sur-devis | `facturation/devis.ts` |
| `diagnostic.incident` | 1 | connecte | texte : texte? | ne modifie rien | demo | `plateforme/technique.ts` |
| `document.annuler` | 1 | établissement : documents.emettre | motif : texte, documentId : texte | même état | introuvable | `scolarite/index.ts` |
| `document.emettre` | 1 | établissement : documents.emettre | type : texte, matricule : texte | nouvel élément | introuvable, sortie | `scolarite/index.ts` |
| `essai.ouvrir` | 1 | équipe UniTrack : facturation ; connexion récente | demandeId : texte, jours : entier? | même état | contact, introuvable | `facturation/essais.ts` |
| `etudiant.orienter` | 1 | établissement : etudiants.gerer | filiere : texte, niveau : texte, nature : texte, groupe : texte?, annee : texte?, matricule : texte | même état | annee, introuvable, sortie | `scolarite/index.ts` |
| `etudiant.sortir` | 1 | établissement : etudiants.gerer | motif : texte, matricule : texte | même état | introuvable | `scolarite/index.ts` |
| `etudiants.importer` | 1 | établissement : etudiants.gerer | lignes : objets?, simulation : booleen? | même état | – | `scolarite/index.ts` |
| `examen.annuler` | 1 | établissement : structure.gerer | id : texte | même état | introuvable | `pedagogie/examens.ts` |
| `examen.enregistrer` | 1 | établissement : structure.gerer | visible : booleen?, session : texte, confirmer : booleen?, debut : texte, minutes : entier, id : texte?, matiereId : texte, salle : texte?, groupe : texte?, surveillantId : texte? | refusé | examen-annule, examen-conflit, matiere, surveillant | `pedagogie/examens.ts` |
| `examen.verifier` | 1 | établissement : structure.gerer ; ouverte en lecture seule | debut : texte, minutes : entier, id : texte?, matiereId : texte, salle : texte?, groupe : texte?, surveillantId : texte? | ne modifie rien | matiere, surveillant | `pedagogie/examens.ts` |
| `export.lire` | 1 | établissement : export.lire ; ouverte en lecture seule | collection : texte, apres : texte? | ne modifie rien | campus | `etablissement/index.ts` |
| `facture.avoir` | 1 | équipe UniTrack : facturation ; connexion récente | montant : montant, motif : texte, cle : texte, factureId : texte | reconnu par sa clé | introuvable, montant | `facturation/paiements.ts` |
| `facture.relancer` | 1 | équipe UniTrack : facturation | factureId : texte | nouvel élément | facture-close | `facturation/paiements.ts` |
| `fichier.ouvrir` | 1 | établissement : tout membre actif ; ouverte en lecture seule | chemin : texte | ne modifie rien | – | `fichiers/index.ts` |
| `filiere.enregistrer` | 1 | établissement : structure.gerer | code : texte, niveaux : textes?, campusId : texte?, nom : texte, departementId : texte?, active : booleen? | même état | code-filiere, niveaux | `etablissement/index.ts` |
| `frais.annuler` | 1 | établissement : finances.gerer ; connexion récente | motif : texte, encaissementId : texte | refusé | cloture, encaissement-clos, introuvable, module | `scolarite/index.ts` |
| `frais.cloturer` | 1 | établissement : finances.gerer ; connexion récente | jour : texte | refusé | campus, cloture, date, module | `scolarite/index.ts` |
| `frais.creer` | 1 | établissement : finances.gerer | libelle : texte, cle : texte, echeances : objets?, promoId : texte?, matricules : textes?, groupe : texte? | reconnu par sa clé | echeances, introuvable, module, montant | `scolarite/index.ts` |
| `frais.encaisser` | 1 | établissement : finances.gerer | montant : montant, cle : texte, fraisId : texte, moyen : texte, reference : texte? | reconnu par sa clé | cloture, introuvable, module, montant | `scolarite/index.ts` |
| `frais.remise` | 1 | établissement : finances.gerer ; connexion récente | montant : montant, nature : texte, motif : texte, fraisId : texte | nouvel élément | introuvable, module, montant | `scolarite/index.ts` |
| `heures.declarer` | 1 | établissement : classes.enseigner | promoId : texte, seanceId : texte, date : texte, statut : texte, motif : texte? | même état | heures-validees, seance, seance-avenir | `pedagogie/heures.ts` |
| `heures.valider` | 1 | établissement : structure.gerer | id : texte, motif : texte?, minutes : entier?, statut : texte? | même état | introuvable, motif | `pedagogie/heures.ts` |
| `indisponibilites.enregistrer` | 1 | établissement : classes.enseigner | plages : objets | même état | – | `pedagogie/heures.ts` |
| `justificatif.ouvrir` | 1 | équipe UniTrack : facturation | contratId : texte?, paiementId : texte? | ne modifie rien | introuvable | `fichiers/index.ts` |
| `membre.inviter` | 1 | établissement : membres.gerer ; connexion récente | email : texte, prenom : texte?, nom : texte?, campus : textes?, roles : textes?, droits : textes? | nouvel élément | roles | `etablissement/index.ts` |
| `membre.roles` | 1 | établissement : membres.gerer ; connexion récente | uid : texte, accesDu : texte?, accesAu : texte?, campus : textes?, roles : textes?, droits : textes? | même état | introuvable, roles, soi-meme | `etablissement/index.ts` |
| `membre.statut` | 1 | établissement : membres.valider ou membres.gerer | uid : texte, statut : texte | même état | introuvable, soi-meme | `etablissement/index.ts` |
| `offre.enregistrer` | 1 | équipe UniTrack : offres ; connexion récente | offreId : texte, modules : textes?, campusMax : entier?, stockageMo : entier?, nom : texte, description : texte?, essaiJours : entier?, graceJours : entier?, renouvellementAuto : booleen?, retard : texte?, publiee : booleen?, ordre : entier?, devise : texte, tranches : objets?, dureeMois : entier?, optionsModules : objet? | nouvel élément | devise, invalide, tranches | `facturation/offres.ts` |
| `offre.visibilite` | 1 | équipe UniTrack : offres | offreId : texte, publiee : booleen? | même état | – | `facturation/offres.ts` |
| `paiement.rejeter` | 1 | équipe UniTrack : facturation | motif : texte, paiementId : texte | refusé | paiement-clos | `facturation/paiements.ts` |
| `paiement.rembourser` | 1 | équipe UniTrack : facturation ; connexion récente | montant : montant, motif : texte, cle : texte, reference : texte, paiementId : texte | reconnu par sa clé | montant, paiement-clos, remboursement | `facturation/paiements.ts` |
| `paiement.saisir` | 1 | équipe UniTrack : facturation | factureId : texte, montant : montant, devise : texte, reference : texte, justificatif : objet? | refusé | devise, facture-close, introuvable, reference | `facturation/paiements.ts` |
| `paiement.valider` | 1 | équipe UniTrack : facturation ; connexion récente | montant : montant, paiementId : texte | refusé | devise, facture-close, introuvable, paiement-clos, rapprochement | `facturation/paiements.ts` |
| `parametres.enregistrer` | 1 | établissement : parametres.gerer | langue : texte?, ville : texte?, inscriptionEtudiants : texte?, calendrier : objet? | même état | calendrier, date, periode | `etablissement/index.ts` |
| `parametres.frais` | 1 | établissement : parametres.gerer | actif : booleen? | même état | module | `etablissement/index.ts` |
| `parametres.logo` | 1 | établissement : parametres.gerer | png : texte? | même état | logo | `pedagogie/examens.ts` |
| `plateforme.acces.demander` | 1 | équipe UniTrack : assistance ; connexion récente | motif : texte, heures : entier? | nouvel élément | introuvable | `plateforme/index.ts` |
| `plateforme.acces.diagnostic` | 1 | équipe UniTrack : assistance ; connexion récente | demandeId : texte | ne modifie rien | acces-support, introuvable | `plateforme/index.ts` |
| `plateforme.annonce` | 1 | équipe UniTrack : assistance | institutions : textes?, titre : texte, texte : texte, niveau : texte?, jours : entier? | nouvel élément | – | `plateforme/index.ts` |
| `plateforme.code` | 1 | équipe UniTrack : etablissements | – | ne modifie rien | introuvable | `plateforme/index.ts` |
| `plateforme.consommation` | 1 | équipe UniTrack : etablissements | – | ne modifie rien | introuvable | `plateforme/index.ts` |
| `plateforme.courriel` | 1 | équipe UniTrack : etablissements | courrielId : texte | même état | introuvable | `plateforme/index.ts` |
| `plateforme.echeances` | 1 | équipe UniTrack : facturation | – | même état | – | `plateforme/index.ts` |
| `plateforme.equipe` | 1 | équipe UniTrack : proprietaire ; connexion récente | permissions : textes?, email : texte, nom : texte, actif : booleen? | même état | compte, proprietaire | `plateforme/index.ts` |
| `plateforme.etat` | 1 | équipe UniTrack : etablissements ; connexion récente | etat : texte, motif : texte? | refusé | etat, introuvable | `plateforme/index.ts` |
| `plateforme.fiche` | 1 | équipe UniTrack : etablissements | nom : texte, sigle : texte?, pays : texte, ville : texte?, contact : texte, email : texte | même état | introuvable | `plateforme/index.ts` |
| `plateforme.horloge` | 1 | équipe UniTrack : proprietaire | jours : entier | même état | demo | `plateforme/index.ts` |
| `plateforme.indicateurs` | 1 | équipe UniTrack : facturation | jours : entier? | ne modifie rien | – | `plateforme/index.ts` |
| `plateforme.invitation` | 1 | équipe UniTrack : etablissements ; connexion récente | email : texte, contact : texte | nouvel élément | introuvable | `plateforme/index.ts` |
| `plateforme.relancer` | 1 | équipe UniTrack : assistance | id : texte | refusé | introuvable | `plateforme/technique.ts` |
| `plateforme.societe` | 1 | équipe UniTrack : proprietaire ; connexion récente | – | même état | – | `plateforme/index.ts` |
| `plateforme.technique` | 1 | équipe UniTrack : assistance | – | ne modifie rien | – | `plateforme/technique.ts` |
| `plateforme.ticket` | 1 | équipe UniTrack : assistance | ticketId : texte, texte : texte, statut : texte? | nouvel élément | introuvable | `plateforme/index.ts` |
| `public.bon` | 1 | public | contratId : texte, numero : texte, date : texte?, fichier : objet?, demandeId : texte, suivi : texte | refusé | bon-clos, introuvable | `facturation/devis.ts` |
| `public.candidature` | 1 | public | email : texte, code : texte, filiere : texte, niveau : texte, prenom : texte, nom : texte, telephone : texte?, message : texte? | refusé | candidature, code-etablissement | `scolarite/index.ts` |
| `public.confirmer` | 1 | public | demandeId : texte, code : texte | refusé | code, introuvable, trop-essais | `facturation/demandes.ts` |
| `public.demande` | 1 | public | email : texte, offreId : texte, type : texte?, etablissement : texte, sigle : texte?, contact : texte, telephone : texte?, pays : texte, ville : texte?, langue : texte?, fuseau : texte?, statutJuridique : texte?, etudiants : entier, campus : entier?, message : texte? | nouvel élément | offre | `facturation/demandes.ts` |
| `public.devis` | 1 | public | accepte : booleen?, signataire : texte?, devisId : texte, conditionsAcceptees : booleen?, demandeId : texte, suivi : texte | refusé | conditions, devis-clos, devis-expire, introuvable | `facturation/devis.ts` |
| `public.etablissement` | 1 | public | code : texte | ne modifie rien | code-etablissement | `etablissement/index.ts` |
| `public.invitation` | 1 | public | jeton : texte | ne modifie rien | invitation, invitation-expiree | `etablissement/index.ts` |
| `public.offres` | 1 | public | – | ne modifie rien | – | `facturation/offres.ts` |
| `public.paiement` | 1 | public | factureId : texte, demandeId : texte, suivi : texte | refusé | devise, facture-close, introuvable, reference | `facturation/paiements.ts` |
| `public.suivi` | 1 | public | demandeId : texte, suivi : texte | ne modifie rien | introuvable | `facturation/demandes.ts` |
| `public.verification` | 1 | public | code : texte | ne modifie rien | verification | `scolarite/index.ts` |
| `qcm.creer` | 1 | établissement : classes.enseigner | classeId : texte, questions : objets?, cle : texte, titre : texte, consigne : texte?, chapitre : texte?, typeNote : texte?, deadline : texte | reconnu par sa clé | classe-archivee, introuvable, qcm | `pedagogie/classes.ts` |
| `qcm.repondre` | 1 | établissement : classes.rejoindre | devoirId : texte, reponses : entiers? | même état | qcm | `pedagogie/classes.ts` |
| `rapports.lire` | 1 | établissement : rapports.lire | annee : texte?, campusId : texte?, filiere : texte? | ne modifie rien | annee | `scolarite/index.ts` |
| `reclamation.deposer` | 1 | établissement : reclamations.deposer | objet : texte, reference : texte?, texte : texte | nouvel élément | – | `scolarite/index.ts` |
| `reclamation.traiter` | 1 | établissement : reclamations.traiter | reclamationId : texte, statut : texte, reponse : texte? | refusé | introuvable, reclamation-close | `scolarite/index.ts` |
| `structure.enregistrer` | 1 | établissement : structure.gerer | type : texte, id : texte?, parentId : texte?, nom : texte, places : entier?, active : booleen?, campusId : texte? | nouvel élément | quota-campus | `etablissement/index.ts` |
| `support.repondre` | 1 | établissement : parametres.gerer ; connexion récente | accorde : booleen?, demandeId : texte | refusé | acces-clos | `etablissement/index.ts` |
| `ticket.ecrire` | 1 | établissement : assistance.gerer ; ouverte même suspendu | texte : texte, ticketId : texte?, sujet : texte?, priorite : texte? | nouvel élément | – | `etablissement/index.ts` |
