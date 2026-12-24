# Démonstration

Deux universités fictives, uniquement sur votre Mac. Aucun paiement, email ou SMS réel.

## Lancer

**1. Premier terminal**, à la racine du projet. À faire une fois :

```bash
npm --prefix functions ci && npm --prefix firebase_tests ci
```

Démarrer les émulateurs, et laisser cette fenêtre ouverte :

```bash
npm --prefix firebase_tests run emulateurs
```

**2. Deuxième terminal**, quand « All emulators ready » s'affiche :

```bash
npm --prefix firebase_tests run demo
```

Les codes d'accès de l'établissement et de la classe s'affichent. Ils changent à chaque remise à zéro.

**3. Ouvrir l'application :**

```bash
flutter run -d web-server --web-hostname localhost --web-port 5050 --dart-define=USE_FIREBASE_EMULATORS=true
```

Puis, dans votre navigateur : **http://localhost:5050**, et **http://localhost:5050/platform** pour votre console.

## Comptes

Mot de passe commun : `demo1234`. Adresse : `<compte>@unitrack.test`.

| Compte | Où | Rôle |
|---|---|---|
| `proprietaire` | Console | Vous. Code du second facteur : `npm --prefix firebase_tests run code` |
| `directiona`, `scolarite`, `caisse` | A | Administrateur, scolarité, finances |
| `enseignant` | **A et B** | Enseignant partagé |
| `enseignant2` | A | Enseignant |
| `etudiant`, `karim`, `lina`, `youcef` | A | RSS L2 |
| `nour`, `rima` | A | RSS L3, DSI L1 |
| `directionb`, `scolariteb` | B | Administrateur, scolarité |
| `mariem`, `ahmed` | B | RSS L2 |
| `attente` | — | Demande d'accès déposée dans A |
| `nouveau` | — | Compte sans établissement |

## Ce qui distingue A et B

| | Université Fictive A | Université Fictive B |
|---|---|---|
| Offre | Pro | Essentiel |
| Ouverture | Deux virements, puis activation | Bon de commande, facture encore due |
| En cas de retard | Lecture seule après la grâce | Continuité |
| Codes, salles et matières | RSS L2, mêmes noms | RSS L2, mêmes noms |
| Barème | Examen 50 %, semestre validé à 10 | Examen 60 %, semestre validé à 12 |
| Cours, devoirs, notes | Les siens | Les siens, marqués « (B) » |
| Frais de scolarité | Activés | Désactivés |

Deux prospects attendent aussi : **Institut Fictif C** (demande à traiter) et **École Fictive D** (virement à vérifier).

## Visite en dix minutes

1. **Console** → Vue générale. Cliquez sur « Factures à régler » pour voir le détail.
2. Facturation → le virement de l'École D → **Valider**. Son espace est créé, une seule fois.
3. Déconnexion → `enseignant` → choisissez B, puis A : mêmes matières, contenus différents.
4. Dans A, Classes → « Algorithmique L2 » : fil, travaux, participants, notes, ressources.
5. `scolarite` → Résultats → publiez, puis rectifiez avec un motif.
6. `scolarite` → Examens : « Virtualisation » est un brouillon. Rendez-le visible, puis regardez l'emploi du temps de `nour`.
7. `etudiant` → Bulletin.
8. `directiona` → Abonnement : le contrat, vu par le client. Un étudiant n'a pas accès à cette page.

Pour simuler une expiration : console → Paramètres et audit → **Avancer l'horloge**. Cette action n'existe pas hors des émulateurs.

## Remettre à zéro

`demo` efface puis recrée tout. Pour vider seulement :

```bash
npm --prefix firebase_tests run vider
```

Ces commandes ne savent joindre que `127.0.0.1`. Elles ne peuvent pas atteindre un vrai projet Firebase.

## Parcours automatique

Il rejoue la visite et relit les données sur le serveur. Avec un `chromedriver` de la version de Chrome sur le port 4444 :

```bash
flutter drive -d web-server --browser-name chrome --driver test_driver/integration_test.dart --target integration_test/parcours_test.dart --dart-define=USE_FIREBASE_EMULATORS=true
```

Sur iPhone simulé ou Android, remplacez `-d web-server --browser-name chrome` par `-d <appareil>`. Relancez `demo` avant chaque passage.
