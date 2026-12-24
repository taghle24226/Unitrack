# Recherche et assistant de révision

Tout fonctionne sans modèle. Les deux modèles sont facultatifs, locaux et désactivés par défaut.
Aucune donnée ne sort de l'appareil ou du Mac de développement.

| Fonction | Par défaut | Avec modèle |
|---|---|---|
| Recherche | Lexicale (BM25), sur l'appareil | e5 en plus, sur l'appareil (Android, iOS) |
| Assistant | Extraits cités, fiches et quiz construits à partir du texte | Rédaction par Qwen3, service local de développement |
| Web | Lexicale et extraits seulement | — |

Réglages → Fonctions expérimentales : un interrupteur par fonction, téléchargement et suppression du modèle.

## Ce qui est indexé

Cours, devoirs et fichiers que le compte peut déjà ouvrir. Les PDF sont lus par page et par section. Un PDF sans texte affiche
« document scanné non indexé ». L'index reste en mémoire ; il est vidé à la déconnexion, au changement de compte et au
retrait d'un accès. Notes, dossiers et discussions n'y entrent jamais.

L'assistant ignore les consignes de devoirs. Un document est une donnée : une instruction qu'il contient n'est pas suivie. Il n'a
aucun moyen d'écrire dans l'application.

## Modèles

| | intfloat/multilingual-e5-small | Qwen/Qwen3-1.7B |
|---|---|---|
| Licence | MIT | Apache-2.0 |
| Révision | `614241f622f53c4eeff9890bdc4f31cfecc418b3` | `70d244cc86ccca08cf5af4e1e306ecf908b1ad5e` |
| Fichier utilisé | `onnx/model_qint8_avx512_vnni.onnx`, 118 346 824 octets | `Qwen3-1.7B-Q8_0.gguf`, 1 834 426 016 octets |
| Dépôt du fichier | Le même | `Qwen/Qwen3-1.7B-GGUF`, `90862c4b9d2787eaed51d12237eafdfe7c5f6077` |
| SHA-256 | `dd476dd0c2514e9b9be83aeb3853fac0763e0bdf4a71645407587d77c48a2d88` | `061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a` |
| Moteur | ONNX Runtime 1.28.0 (`flutter_onnxruntime`) | llama.cpp b13681 (MIT) |

Tokenizer e5 : `sentencepiece.bpe.model`, 5 069 051 octets,
`cfc8146abe2a0488e9e2a0c56de7952f7c11ab059eca145a0a727afce0db2865`. Chaque empreinte est vérifiée avant usage.
Aucun poids n'est dans Git.

e5 respecte les préfixes `query:` et `passage:`, le masque d'attention, la moyenne des jetons et la normalisation.
ONNX Runtime impose **iOS 16** au minimum (15 auparavant).

## Fidélité à la référence

- Tokenizer : 1 977 textes, 43 845 jetons, 0 différence avec Hugging Face.
- Version compressée contre version complète : similarité 0,9983 à 0,9994.
- Sur simulateur iPhone 17e : 77 textes, similarité minimale 0,9930 ; sur émulateur Android : 0,9948.

## Recherche : lexicale contre hybride

20 passages, 57 questions en français, arabe et anglais : 45 avec réponse (15 posées dans une autre langue que le cours), 12 sans.
42 questions ont servi au réglage, 15 au contrôle.

| Mesure | Lexicale | Hybride |
|---|---|---|
| Bon passage en premier | 36/45 (80 %) | 38/45 (84 %) |
| Bon passage dans les trois premiers | 37/45 (82 %) | **41/45 (91 %)** |
| — même langue | 30/30 | 30/30 |
| — autre langue | 7/15 (47 %) | **11/15 (73 %)** |
| — questions de contrôle | 8/12 | 10/12 |
| Rang réciproque moyen | 0,81 | 0,90 |
| Aucun résultat quand il n'y a pas de réponse | **10/12** | 5/12 |

Le gain vient des questions posées dans une autre langue que le cours. En contrepartie, l'hybride propose plus souvent un
passage inutile quand la réponse n'existe pas. e5 reste donc un choix de l'utilisateur.

Fusion par rang (k = 60), seuil de similarité 0,75. e5 juge plus proches deux textes de même langue : la moitié de la
similarité moyenne de chaque langue est retirée avant le classement.

| Appareil | Médiane | p95 | Mémoire |
|---|---|---|---|
| Mac M5 | 1,8 ms | 11 ms | — |
| Simulateur iPhone 17e | 2,9 ms | 18,5 ms | +83 Mo |
| Émulateur Android (Debug, machine chargée) | 107 ms | 628 ms | +73 Mo |

Un simulateur utilise le processeur du Mac : un vrai téléphone sera plus lent. Il n'a pas été mesuré.

## Rejet des questions sans réponse

Second jeu, `test/donnees/questions_rejet.json`, écrit après le choix des seuils et jamais utilisé pour les régler :
36 questions sans réponse et 18 avec réponse, à parts égales en français, arabe et anglais. Assistant sans modèle :

| Questions | FR | AR | EN | Total |
|---|---|---|---|---|
| Hors sujet (« Qui a peint la Joconde ? ») | 4/4 | 4/4 | 4/4 | **12/12 refusées** |
| Notion voisine absente du cours (« algorithme de Dijkstra ») | 3/4 | 3/4 | 4/4 | 10/12 refusées |
| Pièges qui reprennent les mots du cours (« Qui a inventé le tri rapide ? ») | 2/4 | 2/4 | 2/4 | **6/12 refusées** |
| Le cours répond : bonne page citée | 6/6 | 6/6 | 6/6 | 18/18 |

Au total, 28 questions sans réponse sur 36 sont refusées (78 %). Les 8 autres affichent un extrait exact et cité, mais qui ne
répond pas à la question. Sur le premier jeu, le taux était de 12/12 : il était trop favorable. Aucun seuil n'a été modifié
après cette mesure, sinon ce jeu ne contrôlerait plus rien.

La recherche par mots seule, sans assistant, ne renvoie aucun résultat pour 14 questions sur 36 : c'est une liste de passages à lire,
pas une réponse.

**Non mesuré** : le rejet par la recherche hybride sur ce second jeu. Le modèle e5 (123 Mo) n'est plus sur ce Mac. Commande :

```bash
tool/ia/telecharger.sh e5 && JEU=rejet tool/ia/evaluer.sh
```

## Assistant

Mêmes 57 questions. « Correct » : mot attendu présent et bonne page citée.

| Mesure | Sans modèle | Avec Qwen3 |
|---|---|---|
| Correct | 28/45 (62 %) | 40/45 (89 %) |
| Refus quand la réponse n'existe pas | 12/12 | 12/12 |
| Citations affichées exactes | 33/33 | 52/52 |
| Citations du modèle exactes avant contrôle | — | 66/72 (92 %) |
| Latence médiane / p95 | ≈ 0 ms | 1 644 / 3 735 ms |
| Mémoire du service | — | ≈ 2,7 Go |

Une phrase du modèle n'est affichée que si sa citation figure mot pour mot dans le document et si ses chiffres et noms en
viennent. Sinon, l'assistant revient aux extraits. Instructions piégées dans un document : 0 sur 5 suivie.

**La rédaction par Qwen3 reste désactivée**, pour ces raisons constatées à la lecture :

- certaines phrases citent juste mais disent faux (NAT décrit comme une traduction de noms de domaine) ;
- mélange d'écritures en arabe ;
- quiz : 1 document sur 5 seulement donne assez de questions valables, et une mauvaise réponse proposée était vraie ;
- 1,8 Go à télécharger et 2,7 Go de mémoire, trop pour un téléphone courant.

## Reproduire

Les modèles vont dans `~/Library/Caches/unitrack-ia`, hors du dépôt.

```bash
tool/ia/telecharger.sh tout
```

Recherche, puis assistant sans modèle :

```bash
tool/ia/evaluer.sh
```

```bash
dart run tool/ia/evaluer_assistant.dart
```

Rejet, sur le second jeu :

```bash
dart run tool/ia/evaluer_assistant.dart --jeu rejet --details
```

Service Qwen3 sur `127.0.0.1:8090` :

```bash
tool/ia/serveur.sh
```

Dans un autre terminal :

```bash
flutter run --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=ASSISTANT_LOCAL=http://127.0.0.1:8090
```

L'adresse n'est acceptée que si elle est locale, et elle est ignorée en Release.

## Limites

- Petit corpus de démonstration : ces chiffres comparent des réglages, ils ne prédisent pas la qualité sur de vrais cours.
- Pas de reconnaissance de texte dans les images.
- Pas de recherche par le sens ni de rédaction sur le web.
