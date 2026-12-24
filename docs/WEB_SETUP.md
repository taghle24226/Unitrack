# Version web

La version web partage tout le code de l'application mobile. Elle s'ouvre dans Chrome, Safari, Edge ou Firefox,
sur ordinateur comme sur téléphone.

## Essayer en local, sans toucher à la production

1. Démarrer les émulateurs Firebase et charger les données fictives (voir le [README](../README.md)).
2. Lancer la version web :
   ```bash
   flutter run -d web-server --web-hostname localhost --web-port 5050 --dart-define=USE_FIREBASE_EMULATORS=true
   ```
3. Ouvrir `http://localhost:5050` dans le navigateur.

Gardez **`localhost`** (pas `127.0.0.1`) et le mode debug : c'est à cette condition que le module Firebase rebranche
les émulateurs avant de relire la session après un rechargement de page. Sinon, la session est perdue au rechargement,
en local uniquement.

## Mettre en ligne

### 1. Déclarer l'application web dans Firebase (une seule fois)

Le projet `unitrack-2026` n'a pas encore d'application web. Tant qu'elle manque, la version web affiche
« UniTrack n'est pas encore disponible sur le web » au lieu d'une page blanche.

1. Console Firebase → ⚙️ **Paramètres du projet** → **Vos applications** → **Ajouter une application** → **Web**.
2. Noter l'`appId` (`1:720225884111:web:…`) et l'`apiKey` affichés.
3. Soit relancer `flutterfire configure --platforms=android,ios,web` (met à jour `lib/firebase_options.dart`),
   soit passer les deux valeurs à la compilation (étape 2).

Ces valeurs identifient le projet ; elles ne sont pas secrètes. La protection vient des règles Firestore et Storage.

### 2. Compiler

```bash
flutter build web --release --dart-define=FIREBASE_WEB_APP_ID=<appId> --dart-define=FIREBASE_WEB_API_KEY=<apiKey>
```

Le site se trouve dans `build/web`.

### 3. Héberger

`firebase.json` contient déjà la configuration Firebase Hosting (toutes les adresses renvoient vers l'application,
`index.html` jamais mis en cache) :

```bash
firebase deploy --only hosting
```

Ajouter ensuite le domaine du site dans Console Firebase → **Authentication** → **Paramètres** → **Domaines autorisés**
s'il n'y est pas (les domaines `*.web.app` et `*.firebaseapp.com` du projet y sont par défaut).

### 4. Autoriser la lecture des PDF par la recherche

Pour lire le texte d'un PDF, le navigateur demande l'accord du stockage (CORS). Créer `cors.json` :

```json
[{"origin": ["https://<votre-domaine>"], "method": ["GET"], "maxAgeSeconds": 3600}]
```

```bash
gcloud storage buckets update gs://<bucket> --cors-file=cors.json
```

Sans ce réglage, tout fonctionne sauf la recherche dans le contenu des PDF et leur ouverture à une page précise. Non vérifié sur
le vrai projet.

## Différences avec le mobile

| Sujet | Web |
|---|---|
| Fichiers joints | Lus en mémoire par le navigateur (20 Mo maximum, comme sur mobile) |
| Bulletin PDF | Téléchargé dans le dossier Téléchargements (menu de partage si le navigateur le propose) |
| Adresses | Chaque écran a sa propre adresse : favoris, rechargement et bouton Retour fonctionnent |
| Session | Conservée par le navigateur jusqu'à la déconnexion |
| Mode hors connexion | Lecture limitée au cache de la session en cours |
| Recherche | Par mots ; la recherche par le sens est réservée aux téléphones |
| Rappels d'échéance | Absents |
| Notifications push | Non disponibles (pas plus que sur mobile) |
| Connexion Google | Masquée, comme sur mobile |
