# UniTrack Connect

Deux sens, un seul réseau. Un enseignant propose ses heures libres à d'autres établissements ; un établissement cherche un vacataire.
Personne ne paie : ni commission, ni publicité, ni vente de CV.

## Où ouvrir

| Qui | Chemin |
|---|---|
| Enseignant | Accueil → **Opportunités** (un geste) |
| Recruteur | Menu → **Recrutement** |
| Administrateur | **Réglages** → carte « Recrutement de vacataires » pour activer ou arrêter ; **Accès** pour nommer un recruteur |
| Propriétaire UniTrack | Console → **Réseau de vacations** : totaux, réglages, signalements, demandes d'aide |

## Activer, puis désactiver

Deux interrupteurs, tous deux éteints hors des émulateurs :

1. la plateforme ouvre le réseau (Console → Réseau de vacations) ;
2. chaque établissement l'active pour lui (Réglages).

Commencez par un ou deux établissements d'essai. Pour arrêter, éteignez l'un ou l'autre : les pages disparaissent, plus rien n'est envoyé,
et le reste d'UniTrack continue. **Aucune donnée n'est effacée** ; rallumer rend tout tel quel. Aucune migration n'est nécessaire : tout
est rangé sous `reseau/v1`, à part des données existantes.

## Le parcours

1. L'enseignant ouvre son espace, choisit ses disciplines et accepte ou non les alertes.
2. Il propose des créneaux. Il voit **qui sera prévenu** avant de publier.
3. L'établissement reçoit la fiche et peut demander un contact. L'enseignant accepte ou refuse avant toute discussion.
4. Dans l'autre sens, l'établissement publie une offre. Chaque enseignant abonné à la discipline reçoit **une seule** alerte, même s'il
   travaille dans trois établissements.
5. L'enseignant voit ce qui correspond (discipline, niveaux, créneaux communs) et ce qui reste à voir ensemble.
6. La discussion permet messages, CV, entretien et proposition d'horaires.
7. La mission existe quand **les deux** ont accepté. Le créneau disparaît des disponibilités, le reste demeure proposé.
8. L'administration valide ensuite le vacataire. Ni contrat, ni paie, ni accès aux dossiers étudiants ne sont créés automatiquement.

## Ce que chacun voit

| | Enseignant | Recruteur affecté | Autre agent | Autre établissement | Étudiant | UniTrack |
|---|---|---|---|---|---|---|
| Fiche publiée | la sienne | si destinataire | si habilité | si destinataire | non | non |
| Discussion | la sienne | oui | non | non | non | non |
| CV | les siens | versions partagées avec lui | non | non | non | non |
| Compte rendu interne | non | oui | non | non | non | non |
| Agenda privé | le sien | « libre » ou « pas libre » | non | non | non | non |

Un créneau occupé est annoncé comme indisponible, jamais avec la raison ni le nom de l'autre employeur. Les propres employeurs d'un
enseignant ne sont pas prévenus de sa recherche, sauf s'il les choisit un par un.

## Cycles

| Élément | États |
|---|---|
| Disponibilité | brouillon, publiée, en pause, expirée, retirée |
| Offre | brouillon, publiée, pourvue, expirée, annulée |
| Candidature | envoyée, en discussion, entretien, proposition, confirmée, refusée, retirée |

Une vieille alerte ouvre toujours l'état actuel et n'autorise plus de réponse périmée.

## CV

- PDF seulement, taille réglable (5 Mo par défaut). Le contenu réel est vérifié ; les PDF contenant du code sont refusés.
- Chaque fichier attend une analyse avant tout envoi. **Aucun antivirus réel n'est branché** : hors des émulateurs, un CV reste donc en
  attente et ne peut pas être partagé. C'est voulu.
- L'enseignant choisit la version, vérifie le destinataire et confirme. Aucun envoi collectif.
- Chaque ouverture passe par un lien court, revérifié, et laisse une trace visible par l'enseignant.
- Retirer l'accès bloque les prochaines ouvertures. Une copie déjà téléchargée ne peut pas être effacée.
- Les CV expirés et les fichiers orphelins sont supprimés chaque nuit.

## Horaires et double réservation

La vérification porte sur les cours, examens et missions, trajet compris, juste avant l'accord. Deux accords simultanés sur le même
créneau : un seul aboutit. Les récurrences, dates exclues, jours fériés et changements d'heure sont traités dans le fuseau de l'annonce.

## Alertes

La référence est la boîte de réception dans l'application. La diffusion se fait par pages, reprend après une panne et ne double jamais un
avis. **Les notifications sur téléphone sont simulées** : il manque la configuration Firebase Messaging et la clé APNs d'Apple. Le texte
prévu pour l'écran verrouillé est neutre et ne cite ni nom, ni offre, ni message.

Limites contre l'envoi massif : 20 publications par jour et par établissement, 30 candidatures par jour et par enseignant, 100 premiers
contacts par jour et par établissement, 60 messages par tranche de dix minutes.

## Code et tests

- Règles métier : `functions/src/recrutement`, écrans : `lib/features/recrutement`
- `node tool/module.mjs recrutement` : tests du module
- `integration_test/recrutement_test.dart` : le parcours joué dans l'application
- Où chercher un problème : [DEBUG_MAP](DEBUG_MAP.md)

## Limites connues

- Annuler une mission retire toutes ses séances à venir, pas une seule.
- Un message écrit sans réseau est gardé tant que la page reste ouverte.
- Le référentiel des disciplines est un point de départ : à compléter avec les établissements pilotes.
- Les textes arabes et anglais n'ont pas été relus par une personne dont c'est la langue.
