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
| `agenda.lire` | 1 | connecte | du : texte, au : texte | ne modifie rien | periode-longue | `recrutement/agenda.ts` |
| `agenda.suggerer` | 1 | connecte | – | ne modifie rien | – | `recrutement/agenda.ts` |
| `aide.demander` | 1 | connecte | cle : texte, message : texte, parcours : texte, consentement : booleen, reference : texte?, version : texte?, plateforme : texte?, ecran : texte? | reconnu par sa clé | invalide | `recrutement/console.ts` |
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
| `cv.deposer` | 1 | connecte | nom : texte, base64 : texte, cle : texte | reconnu par sa clé | cv-nombre, cv-taille | `recrutement/cv.ts` |
| `cv.ouvrir` | 1 | connecte | cvId : texte?, partageId : texte? | nouvel élément | cv-rejete | `recrutement/cv.ts` |
| `cv.partager` | 1 | connecte | cvId : texte, filId : texte, confirme : booleen | même état | confirmation, cv-attente | `recrutement/cv.ts` |
| `cv.revoquer` | 1 | connecte | id : texte | même état | – | `recrutement/cv.ts` |
| `cv.supprimer` | 1 | connecte | id : texte | même état | – | `recrutement/cv.ts` |
| `devis.creer` | 1 | équipe UniTrack : facturation | demandeId : texte, offreId : texte, etudiants : entier?, modules : textes?, validiteJours : entier?, retard : texte?, demarrage : texte?, depassementAutorise : booleen?, conditions : texte?, echeanceJours : entier?, lignes : objets? | nouvel élément | contact, introuvable, montant, offre, option, sur-devis | `facturation/devis.ts` |
| `diagnostic.incident` | 1 | connecte | texte : texte? | ne modifie rien | demo | `plateforme/technique.ts` |
| `disponibilite.apercu` | 1 | connecte | cible : texte?, institutions : textes?, exclus : textes? | ne modifie rien | destinataires | `recrutement/profil.ts` |
| `disponibilite.enregistrer` | 1 | connecte | disciplines : textes, matieres : textes?, niveaux : textes?, ville : texte?, modalites : textes?, langues : textes?, presentation : texte?, hebdoMax : entier?, masquerOrigine : booleen?, cible : texte?, institutions : textes?, exclus : textes?, fuseau : texte?, du : texte, au : texte, plages : objets, exceptions : textes?, id : texte?, cle : texte? | reconnu par sa clé | destinataires, disponibilite-close, introuvable | `recrutement/profil.ts` |
| `disponibilite.statut` | 1 | connecte | id : texte, statut : texte, expireLe : texte? | même état | disponibilite-close, introuvable, periode-passee | `recrutement/profil.ts` |
| `disponibilite.supprimer` | 1 | connecte | id : texte | même état | disponibilite-close, introuvable | `recrutement/profil.ts` |
| `document.annuler` | 1 | établissement : documents.emettre | motif : texte, documentId : texte | même état | introuvable | `scolarite/index.ts` |
| `document.emettre` | 1 | établissement : documents.emettre | type : texte, matricule : texte | nouvel élément | introuvable, sortie | `scolarite/index.ts` |
| `engagement.annuler` | 1 | connecte | id : texte, motif : texte | même état | introuvable | `recrutement/propositions.ts` |
| `engagement.heures` | 1 | connecte | id : texte, date : texte, minutes : entier, note : texte? | même état | etat, heures-validees, introuvable, seance, seance-avenir | `recrutement/propositions.ts` |
| `engagement.heures.valider` | 1 | connecte | id : texte, date : texte, minutes : entier?, motif : texte? | même état | etat, introuvable, motif | `recrutement/propositions.ts` |
| `engagement.liberer` | 1 | connecte | id : texte | même état | introuvable | `recrutement/propositions.ts` |
| `engagement.rejoindre` | 1 | connecte | id : texte | même état | introuvable, rattachement | `recrutement/propositions.ts` |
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
| `fil.accepter` | 1 | connecte | filId : texte, accepter : booleen | même état | contact-attente, fil-ferme | `recrutement/fils.ts` |
| `fil.bloquer` | 1 | connecte | filId : texte, bloquer : booleen | même état | fil-ferme | `recrutement/fils.ts` |
| `fil.compteRendu` | 1 | connecte | filId : texte, texte : texte? | même état | etat | `recrutement/fils.ts` |
| `fil.confirmer` | 1 | connecte | filId : texte, propositionId : texte, accepter : booleen | même état | accord-attendu, affiliation, introuvable, offre-close, periode-passee, proposition-close | `recrutement/propositions.ts` |
| `fil.entretien` | 1 | connecte | filId : texte, cle : texte, creneaux : objets, lieu : texte?, lien : texte?, message : texte? | reconnu par sa clé | echeance, lien | `recrutement/fils.ts` |
| `fil.entretien.repondre` | 1 | connecte | filId : texte, entretienId : texte, choix : entier?, annuler : booleen? | refusé | echeance, entretien-clos | `recrutement/fils.ts` |
| `fil.envoyer` | 1 | connecte | filId : texte, texte : texte, cle : texte | reconnu par sa clé | – | `recrutement/fils.ts` |
| `fil.etat` | 1 | connecte | filId : texte, etat : texte, message : texte? | même état | candidature-close, etat | `recrutement/fils.ts` |
| `fil.favori` | 1 | connecte | filId : texte, actif : booleen | même état | etat, favori | `recrutement/fils.ts` |
| `fil.lire` | 1 | connecte | filId : texte | ne modifie rien | – | `recrutement/fils.ts` |
| `fil.lu` | 1 | connecte | filId : texte, n : entier | même état | – | `recrutement/fils.ts` |
| `fil.proposer` | 1 | connecte | filId : texte, cle : texte, du : texte, au : texte, plages : objets, exceptions : textes?, matiere : texte?, modalite : texte?, lieu : texte?, message : texte?, remplace : texte? | reconnu par sa clé | candidature-close, periode-passee | `recrutement/propositions.ts` |
| `fil.signaler` | 1 | connecte | filId : texte, motif : texte | même état | – | `recrutement/fils.ts` |
| `fil.verifier` | 1 | connecte | filId : texte, propositionId : texte | ne modifie rien | introuvable, periode-passee | `recrutement/propositions.ts` |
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
| `parametres.recrutement` | 1 | établissement : parametres.gerer | actif : booleen | même état | reseau-ferme | `recrutement/profil.ts` |
| `plateforme.acces.demander` | 1 | équipe UniTrack : assistance ; connexion récente | motif : texte, heures : entier? | nouvel élément | introuvable | `plateforme/index.ts` |
| `plateforme.acces.diagnostic` | 1 | équipe UniTrack : assistance ; connexion récente | demandeId : texte | ne modifie rien | acces-support, introuvable | `plateforme/index.ts` |
| `plateforme.aide.repondre` | 1 | équipe UniTrack : assistance | id : texte, reponse : texte | même état | introuvable | `recrutement/console.ts` |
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
| `plateforme.reseau` | 1 | équipe UniTrack : assistance | – | ne modifie rien | – | `recrutement/console.ts` |
| `plateforme.reseau.regler` | 1 | équipe UniTrack : proprietaire | actif : booleen, cvMaxMo : entier, cvJours : entier | même état | – | `recrutement/console.ts` |
| `plateforme.reseau.signalement` | 1 | équipe UniTrack : assistance | id : texte | même état | – | `recrutement/console.ts` |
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
| `recrutement.affecter` | 1 | établissement : recrutement.affecter | filId : texte?, offreId : texte?, recruteurs : textes | même état | campus, recruteurs, soi-meme | `recrutement/fils.ts` |
| `recrutement.apercu` | 1 | établissement : recrutement.publier ; ouverte en lecture seule | id : texte | ne modifie rien | introuvable | `recrutement/offres.ts` |
| `recrutement.bord` | 1 | établissement : recrutement.consulter ou recrutement.publier ; ouverte en lecture seule | – | ne modifie rien | – | `recrutement/propositions.ts` |
| `recrutement.cloturer` | 1 | établissement : recrutement.cloturer | id : texte, statut : texte | refusé | introuvable, offre-close | `recrutement/offres.ts` |
| `recrutement.contacter` | 1 | établissement : recrutement.repondre | disponibiliteId : texte?, favoriId : texte?, offreId : texte?, message : texte, cle : texte | reconnu par sa clé | contact-impossible, disponibilite-close, fil-suivi, invalide, offre-close | `recrutement/fils.ts` |
| `recrutement.disponibilite` | 1 | établissement : recrutement.consulter ; ouverte en lecture seule | id : texte | ne modifie rien | introuvable | `recrutement/offres.ts` |
| `recrutement.dupliquer` | 1 | établissement : recrutement.publier | id : texte, cle : texte, decalageJours : entier?, modele : booleen? | reconnu par sa clé | introuvable | `recrutement/offres.ts` |
| `recrutement.heures` | 1 | établissement : recrutement.repondre ou recrutement.publier ; ouverte en lecture seule | mois : texte | ne modifie rien | – | `recrutement/propositions.ts` |
| `recrutement.offre` | 1 | établissement : recrutement.publier | flexible : booleen?, remuneration : montant?, uniteRemuneration : texte?, du : texte, au : texte, plages : objets?, exceptions : textes?, disciplines : textes, matiere : texte, niveaux : textes?, type : texte, volumeTotal : entier?, volumeHebdo : entier?, ville : texte?, lieu : texte?, modalite : texte?, langues : textes?, limite : texte, pieces : textes?, details : texte?, reponseHeures : entier?, campusId : texte?, cle : texte?, id : texte?, modele : booleen? | reconnu par sa clé | campus, introuvable, offre-close | `recrutement/offres.ts` |
| `recrutement.publier` | 1 | établissement : recrutement.publier | id : texte, version : entier | même état | echeance, introuvable, offre-close, version-offre | `recrutement/offres.ts` |
| `recrutement.recruteurs` | 1 | établissement : recrutement.affecter ou recrutement.publier ; ouverte en lecture seule | – | ne modifie rien | – | `recrutement/fils.ts` |
| `recrutement.remplacer` | 1 | établissement : recrutement.publier | id : texte | même état | engagement-actif, introuvable, periode-passee | `recrutement/propositions.ts` |
| `recrutement.supprimer` | 1 | établissement : recrutement.publier | id : texte | même état | introuvable, offre-close | `recrutement/offres.ts` |
| `recrutement.vacataire` | 1 | établissement : membres.gerer | id : texte, accepter : booleen | même état | introuvable, rattachement, soi-meme | `recrutement/propositions.ts` |
| `reseau.appareil` | 1 | connecte | jeton : texte, plateforme : texte, langue : texte?, actif : booleen? | même état | – | `recrutement/profil.ts` |
| `reseau.etat` | 1 | connecte | – | ne modifie rien | – | `recrutement/profil.ts` |
| `reseau.heures` | 1 | connecte | mois : texte | ne modifie rien | – | `recrutement/propositions.ts` |
| `reseau.lu` | 1 | connecte | id : texte? | même état | – | `recrutement/console.ts` |
| `reseau.marquer` | 1 | connecte | id : texte, marque : texte? | même état | introuvable | `recrutement/offres.ts` |
| `reseau.offre` | 1 | connecte | id : texte | ne modifie rien | introuvable | `recrutement/offres.ts` |
| `reseau.ouvrir` | 1 | connecte | – | même état | – | `recrutement/profil.ts` |
| `reseau.profil` | 1 | connecte | disciplines : textes?, matieres : textes?, niveaux : textes?, ville : texte?, villes : textes?, modalites : textes?, langues : textes?, presentation : texte?, hebdoMax : entier?, trajetMinutes : entier?, fuseau : texte?, alertes : booleen?, mode : texte?, accuses : booleen?, favori : booleen?, exclus : textes? | même état | – | `recrutement/profil.ts` |
| `reseau.repondre` | 1 | connecte | offreId : texte, message : texte, genre : texte?, cle : texte | reconnu par sa clé | candidature-close, contact-impossible, introuvable, offre-close | `recrutement/fils.ts` |
| `structure.enregistrer` | 1 | établissement : structure.gerer | type : texte, id : texte?, parentId : texte?, nom : texte, places : entier?, active : booleen?, campusId : texte? | nouvel élément | quota-campus | `etablissement/index.ts` |
| `support.repondre` | 1 | établissement : parametres.gerer ; connexion récente | accorde : booleen?, demandeId : texte | refusé | acces-clos | `etablissement/index.ts` |
| `ticket.ecrire` | 1 | établissement : assistance.gerer ; ouverte même suspendu | texte : texte, ticketId : texte?, sujet : texte?, priorite : texte? | nouvel élément | – | `etablissement/index.ts` |
