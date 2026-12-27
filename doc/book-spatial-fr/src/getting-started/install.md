# Installation {#installation}

L'extension a besoin de deux choses : la commande `super` de SuperDB, et les
fichiers de la bibliothèque.

## SuperDB {#superdb}

Installez `super` comme le décrit le
[guide d'installation de SuperDB](https://superdb.org/getting-started/install.html),
avec Homebrew, un binaire précompilé ou `go install`.

>[!NOTE]
> La bibliothèque emploie des fonctions récentes de SuperSQL, que les versions jusqu'à
> la v0.5.0 n'ont pas : une version officielle refuse `geo.spq`.  La bibliothèque sur
> `main` a besoin du moteur expérimental décrit plus bas ; la compilation Go
> `e887166fd`, qui exécutait la bibliothèque jusqu'à la version 2.0.0, n'a pas
> ses fonctions.  `get()`, qu'emploie le fichier facultatif `lib/geo-build-rec.spq`,
> demande la compilation Go `e887166fd` ou une plus récente.

>[!WARNING]
> Depuis le 2026-12-25, la bibliothèque sur `main` a besoin d'un moteur SuperDB expérimental : le moteur Rust de `superdb/super`
> à `4d8853bce` avec les correctifs de la branche
> [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) de notre fourche.  Ils ajoutent les
> fonctions `pack`, `unpack`, `range`, `map` avec arguments, `map_at`, `reverse`, `pairs` et `reduce`, qu'emploient
> les mesures, les prédicats, l'entrée et la sortie WKB et les transformations.  Ils sont proposés à SuperDB
> ([superdb/super#7879](https://github.com/superdb/super/issues/7879)) et ne sont pas encore dans une version officielle :
> sur une compilation officielle, une requête qui appelle l'une de ces fonctions s'arrête à la compilation sur une erreur
> `no such function`, et ne donne aucun résultat faux.  La dernière bibliothèque qui s'exécute sur une compilation officielle est la version
> [2.0.0](https://github.com/gillesclement1/superdb-spatial-extension/commit/ece70fc).

## Construire le moteur expérimental {#building-the-experimental-engine}

Le moteur se construit à partir des sources, avec `cargo`, l'outil de Rust ; la première fois prend quelques minutes.

1. Installez Rust (version stable) avec [rustup](https://rustup.rs), et Git.
2. Récupérez la branche et construisez `super` :

   ```sh
   git clone --branch spatial-engine https://github.com/gillesclement1/super.git superdb-spatial-engine
   cd superdb-spatial-engine
   cargo build --release -p super
   ```

   La commande est `target/release/super`. Placez-la en tête de votre `PATH`, ou copiez-la dans un dossier de votre
   `PATH` (`make install-superust` la copie sous le nom `superust`, à côté d'un `super` officiel).
3. Vérifiez-la, depuis le dossier `lib/` de ce dépôt : la requête ci-dessous a besoin des fonctions du moteur et
   affiche `84786180.`

   ```sh
   super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
   ```

**Mettre à jour.** La branche suit le `main` de SuperDB et elle est rebasée quand SuperDB avance : mettez-la à jour
par une réinitialisation plutôt que par une fusion, puis reconstruisez :

```sh
cd superdb-spatial-engine
git fetch origin
git reset --hard origin/spatial-engine
cargo build --release -p super
```

Quand SuperDB accepte un correctif, celui-ci quitte la branche ; quand ils seront tous acceptés, une version
officielle de SuperDB fera tourner la bibliothèque, et cette section disparaîtra. La page
[Bancs d'essai](../benchmarks.md) donne le commit exact des mesures.

**Lancer les tests.** Le README du dépôt décrit ses vérifications : `sh validation/run-all.sh` les lance toutes, et
l'exécuteur de `doc/book-spatial/runner` fait tourner chaque exemple de ce livre et compare sa sortie.

## Fils d'exécution {#threads}

Le moteur expérimental peut exécuter `values` et `where` sur plusieurs fils d'exécution ; il répartit aussi les valeurs
qu'une fonction garde dans sa mémoïsation, les morceaux d'une récursion et l'encodage de la sortie BSUP.  Cette
fonction est désactivée par défaut : la variable d'environnement `SUPER_THREADS` l'active et donne le nombre de fils (`0` pour
un par cœur de processeur, 16 au plus).  Même alors, une requête reste sur un seul fil quand ses 2 048 premières lignes
ont pris moins de 2 ms ; les petites requêtes ne paient donc rien.  Les résultats sont les mêmes que sur un seul fil, et leur
ordre aussi, partout où un seul fil donne un ordre défini.  Les lignes qui sortent d'un `fork` ou d'une jointure n'ont pas
d'ordre défini, même sur un seul fil : triez-les quand l'ordre compte.  `geo_knn`, `geo_knn_others` et `geo_dbscan`
trient eux-mêmes leur sortie.

## La bibliothèque {#the-library}

La bibliothèque est un ensemble de fichiers `.spq`, rangés dans le dossier `lib/` à côté
des sources de ce livre.  Copiez-les dans n'importe quel dossier : une requête les inclut avec
l'option `-I` de `super`, par leur chemin.

Les fichiers principaux :

| Fichier | Contenu | Requiert (code) | S'emploie aussi avec |
|---|---|---|---|
| `geo-types.spq` | types nommés pour les sortes de géométries (`Point`, …, `GeometryCollection`) ; `geo_typed` et `geo_untyped` entre la forme GeoJSON et la forme typée | | |
| `geo.spq` | géodésie sur l'ellipsoïde WGS 84 : distance, superficie, point sur la surface, boîte englobante, jointure sur grille | `geo-types.spq` | |
| `geo-rel.spq` | tables d'arêtes et de bandes de la base de données ; point dans un polygone (`geo_locate`), relations entre polygones (`geo_relate`) | | |
| `geo-area.spq` | arêtes orientées et croisements ; superficie des intersections, longueur dans un polygone | `geo.spq`, `geo-rel.spq` | |
| `geo-de9im.spq` | la matrice DE-9IM des paires de polygones, et les prédicats qui en découlent | `geo-rel.spq` | `geo-area.spq`, dont `geo_prepare_area` remplit les tables qu'il lit |
| `geo-valid.spq` | validité des polygones, avec la raison | `geo-rel.spq` | |
| `geo-simplify.spq` | simplification de Douglas-Peucker des lignes et des couches de polygones | `geo-rel.spq` | |
| `st.spq` | fonctions scalaires aux noms de PostGIS (`st_area`, `st_contains`, …) | `geo-types.spq`, `geo.spq`, `geo-rel.spq` | |
| `st-extra.spq` | d'autres fonctions scalaires aux noms de PostGIS : projections (systèmes du Québec et fuseaux UTM, `st_transform`), entrée WKT, SVG, KML, GML, geohash, transformations affines, référencement linéaire, … | `geo.spq`, `st.spq` (et donc `geo-rel.spq`) | |
| `geoarrow.spq` | entrée GeoParquet (GeoArrow) | `geo-types.spq` | |

Les autres fichiers (superposition, zone tampon, voisins, formats, enveloppes, …) sont énumérés
avec ce qu'ils requièrent dans `lib/DEPENDS`, et chaque page de référence nomme les fichiers
dont elle a besoin.

Incluez chaque fichier dont un fichier a besoin, directement ou par un autre fichier ;
l'ordre des options `-I` n'a pas d'importance.  Pour les fonctions scalaires de
`st.spq`, c'est `-I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq`.  Un fichier manquant
se manifeste par une erreur « no such function » quand on appelle une fonction qui en a
besoin.

> [!IMPORTANT]
> **Déclarez vos propres constantes entre parenthèses.**  `super` met bout à bout les fichiers de `-I` et la requête
> de `-c` dans une seule portée, et en SuperSQL un nom déclaré l'emporte sur un champ du même nom.  Une constante déclarée
> en tête de requête (`const b = 1`) remplace donc aussi le champ `b` dans la bibliothèque, et une fonction peut
> donner une réponse fausse ou échouer.  Dans une portée à elle, entre parenthèses, une constante n'est vue que par votre requête.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const b = st_makeenvelope(0, 0, 1, 1) values st_contains(b, st_point(0.5, 0.5)) )"
```
```mdtest-output
true
```

Sans les parenthèses, la même requête donne `false`.

## Essayez-la {#try-it}

Dans le dossier des fichiers de la bibliothèque, mesurez une boîte de 0,1 degré sur
0,1 degré à la latitude 46,8° :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
Vous devriez obtenir sa superficie en mètres carrés :
```mdtest-output
84786180.
```
Ensuite, [trouvez où vous êtes](where-are-you.md).
