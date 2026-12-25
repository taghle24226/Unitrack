import '../core/l10n/langue.dart';
import 'backend.dart';

/// Message de chaque refus du serveur, dans la langue de l'utilisateur.
/// Un test vérifie que toutes les clés des fonctions sont présentes ici.
String messageRefus(RefusBackend e) => switch (e.cle) {
      'interdit' ||
      'campus' =>
        t('Vous n\'avez pas l\'autorisation d\'effectuer cette action.'),
      'connexion' => t('Connectez-vous pour continuer.'),
      'second-facteur' =>
        t('La console exige une connexion avec double authentification.'),
      'reconnexion' => t('Confirmez votre mot de passe pour continuer.'),
      'lecture-seule' =>
        t('Cet espace est en lecture seule. Contactez votre administration.'),
      'espace-ferme' =>
        t('Cet espace est fermé. Contactez votre administration.'),
      'invalide' ||
      'action' =>
        t('Une valeur est absente ou incorrecte. Vérifiez votre saisie.'),
      'interne' => e.reference.isEmpty
          ? t('Une erreur inattendue est survenue.')
          : t('Une erreur inattendue est survenue. Référence : {ref}',
              {'ref': e.reference}),
      'version' =>
        t('Cette application est plus récente que le serveur. Réessayez plus tard.'),
      'introuvable' => t('Cet élément n\'existe plus.'),
      'trop-essais' =>
        t('Trop de tentatives. Réessayez dans quelques minutes.'),
      // Examens et identité
      'examen-conflit' =>
        t('Salle, promotion ou surveillant déjà pris à ce moment.'),
      'heure' => t('Heure attendue au format HH:MM.'),
      'horaire' => t('L\'heure de fin doit suivre l\'heure de début.'),
      'seance' => t('Cette séance n\'est pas au planning ce jour-là.'),
      'seance-avenir' => t('Cette séance n\'a pas encore commencé.'),
      'heures-validees' => t('Ces heures sont déjà validées par la scolarité.'),
      'motif' => t('Indiquez le motif de la correction.'),
      'examen-annule' => t('Cet examen est annulé. Créez-en un autre.'),
      'surveillant' =>
        t('Ce surveillant n\'a plus d\'accès actif. Choisissez-en un autre.'),
      'periode' => t('Le dernier jour doit suivre le premier.'),
      'logo' => t('Choisissez une image PNG ou JPEG.'),
      'matiere' => t('Cette matière n\'existe plus.'),
      // Accès
      'invitation' => t('Cette invitation n\'est plus valable.'),
      'invitation-expiree' =>
        t('Cette invitation a expiré. Demandez-en une nouvelle.'),
      'invitation-autre' =>
        t('Cette invitation est destinée à une autre adresse email.'),
      'code-etablissement' =>
        t('Aucun établissement ouvert ne correspond à ce code.'),
      'membre-suspendu' => t('Votre accès à cet établissement est suspendu.'),
      'deja-membre' =>
        t('Vous êtes déjà membre. Demandez ce rôle à votre administration.'),
      'soi-meme' => t('Vous ne pouvez pas modifier votre propre accès.'),
      'responsable' => t('Un responsable doit d\'abord transmettre son rôle.'),
      'roles' => t('Ce rôle ne peut pas être donné ici.'),
      'compte' => t('Cette personne doit d\'abord créer son compte UniTrack.'),
      'proprietaire' => t('L\'accès du propriétaire ne se modifie pas ici.'),
      // Établissement
      'module' => t('Ce module n\'est pas activé.'),
      'quota-campus' => t('Votre contrat ne permet pas un campus de plus.'),
      'quota-etudiants' =>
        t('Le nombre d\'étudiants prévu au contrat serait dépassé.'),
      'calendrier' => t('Indiquez au moins un jour ouvré et un semestre.'),
      'date' || 'annee' => t('Date incorrecte.'),
      'fuseau' => t('Fuseau horaire inconnu.'),
      'code-filiere' =>
        t('Le code n\'accepte que des lettres, des chiffres et des tirets.'),
      'niveaux' => t('Indiquez des niveaux, par exemple L1 ou M2.'),
      'promotion' => t('Cette promotion n\'existe pas dans l\'établissement.'),
      'deja-inscrit' =>
        t('Cet email ou ce matricule est déjà inscrit dans l\'établissement.'),
      'sortie' => t('Cet étudiant a quitté l\'établissement.'),
      'candidature' => t('Une candidature existe déjà pour cette formation.'),
      'candidature-close' => t('Cette candidature a déjà une décision.'),
      'reclamation-close' => t('Cette réclamation est déjà traitée.'),
      'verification' => t('Aucun document ne correspond à ce code.'),
      // Classes
      'code-classe' => t('Code de classe incorrect ou expiré.'),
      'classe-archivee' => t('Cette classe est archivée.'),
      'classe-fermee' => t('Cette classe n\'accepte plus d\'inscription.'),
      'classe-promo' => t('Cette classe est réservée à une autre promotion.'),
      'classe-exclu' => t('Demandez à l\'enseignant de vous réintégrer.'),
      'classes-max' => t('Vous êtes déjà dans trop de classes.'),
      'dernier-enseignant' => t('Une classe garde au moins un enseignant.'),
      'enseignant' =>
        t('Cette personne n\'enseigne pas dans l\'établissement.'),
      'etudiant' => t('Cet étudiant n\'est pas actif dans l\'établissement.'),
      'groupe' => t('Ce groupe n\'existe pas dans la classe.'),
      'devoirs' => t('Choisissez au moins un devoir.'),
      'qcm' =>
        t('Chaque question demande un énoncé et au moins deux propositions différentes.'),
      'volume' => t('Trop d\'éléments pour une seule opération.'),
      // Commercial
      'offre' => t('Cette offre n\'est plus proposée.'),
      'sur-devis' =>
        t('Aucun tarif n\'est prévu pour cet effectif : indiquez un montant.'),
      'option' => t('Ce module n\'a pas de prix dans cette offre.'),
      'tranches' => t('Les tranches doivent être croissantes.'),
      'conditions' => t('Acceptez les conditions pour continuer.'),
      'contact' => t('Le contact n\'a pas encore confirmé son adresse.'),
      'demande' => t('Aucune demande en attente.'),
      'code' => t('Code incorrect ou expiré.'),
      'devis-clos' => t('Ce devis n\'est plus modifiable.'),
      'devis-expire' => t('Ce devis a expiré.'),
      'bon-clos' => t('Ce bon de commande est déjà traité.'),
      'devise' => t('La devise ne correspond pas à la facture.'),
      'montant' => t('Montant incorrect.'),
      'reference' => t('Cette référence de paiement est déjà enregistrée.'),
      'rapprochement' =>
        t('Le montant constaté ne correspond pas au montant déclaré.'),
      'paiement-clos' => t('Ce paiement a déjà été traité.'),
      'facture-close' => t('Cette facture n\'est plus modifiable.'),
      'remboursement' =>
        t('Seul un trop-perçu ou un montant couvert par un avoir se rembourse.'),
      'resilie' => t('Ce contrat est résilié.'),
      'fichier' =>
        t('Le fichier doit être un PDF, un PNG ou un JPEG de 3 Mo maximum.'),
      'etat' => t('L\'établissement est déjà dans cet état.'),
      'acces-support' => t('Aucun accès en cours pour cet établissement.'),
      'acces-clos' => t('Cette demande a déjà été traitée.'),
      'demo' => t('Réservé à la démonstration locale.'),
      // Recrutement entre établissements
      'contact-impossible' => t('Ce contact n\'est pas possible.'),
      'offre-close' => t('Cette offre n\'est plus ouverte.'),
      'disponibilite-close' => t('Cette disponibilité n\'est plus proposée.'),
      'fil-suivi' =>
        t('Un collègue suit déjà cet échange. Demandez à y être affecté.'),
      'contact-attente' =>
        t('La demande de contact n\'est pas encore acceptée.'),
      'fil-ferme' => t('Cette discussion est fermée.'),
      'recruteurs' => t('Choisissez une personne habilitée à recruter.'),
      'lien' => t('Le lien doit commencer par https://.'),
      'echeance' => t('Choisissez une date à venir, dans l\'année.'),
      'entretien-clos' => t('Cet entretien n\'attend plus votre réponse.'),
      'favori' => t('Cet enseignant n\'a pas accepté d\'être gardé en favori.'),
      'version-offre' =>
        t('Cette offre vient d\'être modifiée. Relisez-la avant de publier.'),
      'confirmation' => t('Confirmez l\'envoi du CV à ce destinataire.'),
      'cv-taille' => t('Ce CV est trop lourd. Réduisez sa taille.'),
      'cv-nombre' =>
        t('Vous gardez déjà le nombre maximal de versions. Supprimez-en une.'),
      'cv-attente' =>
        t('Ce CV n\'a pas encore été vérifié. Il ne peut pas être envoyé.'),
      'cv-retire' => t('Ce CV n\'est plus partagé avec vous.'),
      'cv-rejete' => t('Ce fichier a été refusé par l\'analyse.'),
      'reseau-ferme' => t('Les opportunités ne sont pas encore ouvertes.'),
      'affiliation' => t('Réservé aux enseignants d\'un établissement.'),
      'recrutement-ferme' =>
        t('Votre établissement n\'a pas activé le recrutement.'),
      'discipline' => t('Choisissez au moins une discipline.'),
      'periode-longue' => t('Cette période est trop longue. Raccourcissez-la.'),
      'creneaux' => t('Aucun créneau ne tombe pendant cette période.'),
      'destinataires' => t('Choisissez au moins un établissement.'),
      'periode-passee' => t('Cette période est terminée. Modifiez les dates.'),
      'indisponible' =>
        t('L\'enseignant n\'est pas disponible sur tout ce créneau.'),
      'conflit-agenda' => t('Ce créneau chevauche un de vos engagements.'),
      'proposition-close' => t('Une autre proposition a remplacé celle-ci.'),
      'accord-attendu' => t('L\'accord de l\'autre personne est attendu.'),
      'engagement-actif' => t('Annulez d\'abord cette mission.'),
      'rattachement' => t('Ce rattachement n\'est plus à valider.'),
      // Frais de scolarité
      'echeances' => t('Indiquez des étudiants et au moins une échéance.'),
      'encaissement-clos' => t('Cet encaissement est déjà annulé.'),
      'cloture' => t('La caisse de ce jour est clôturée.'),
      _ => e.message.isEmpty
          ? t('Une erreur inattendue est survenue.')
          : e.message,
    };
