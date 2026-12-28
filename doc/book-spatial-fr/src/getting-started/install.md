# Installation {#installation}

L'installation comprend deux éléments : la commande `super` de SuperDB et les fichiers de la bibliothèque.

## SuperDB {#superdb}

Installez `super` en suivant le [guide d'installation de SuperDB](https://superdb.org/getting-started/install.html) :
avec Homebrew, à partir d'un binaire précompilé ou avec `go install`.

>[!NOTE]
> La bibliothèque emploie des fonctions récentes de SuperSQL, absentes des versions
> officielles jusqu'à la v0.5.0 : celles-ci refusent `geo.spq`. La bibliothèque de la
> branche `main` exige le moteur expérimental décrit plus bas. La compilation Go
> `e887166fd`, avec laquelle fonctionnait la bibliothèque jusqu'à la version 2.0.0,
> n'offre pas ces fonctions. Le fichier facultatif `lib/geo-build-rec.spq` emploie `get()`, qui
> exige la compilation Go `e887166fd` ou une plus récente.

>[!WARNING]
> Depuis le 2026-12-25, la bibliothèque de la branche `main` exige un moteur SuperDB expérimental : le moteur Rust de
> `superdb/super` au commit `4d8853bce`, plus les correctifs de la branche
> [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) de notre dépôt dérivé (*fork*). Ces
> correctifs ajoutent les fonctions `pack`, `unpack`, `range`, `map` avec arguments, `map_at`, `reverse`, `pairs` et
> `reduce`, dont se servent les mesures, les prédicats, l'entrée et la sortie WKB ainsi que les transformations. Nous
> les avons proposés à SuperDB ([superdb/super#7879](https://github.com/superdb/super/issues/7879)), mais aucune version
> officielle ne les contient encore. Sur une compilation officielle, une requête qui appelle l'une de ces fonctions
> s'arrête donc dès la compilation, sur une erreur `no such function` : elle ne produit jamais de résultat faux. La
> dernière version de la bibliothèque compatible avec une compilation officielle est la version
> [2.0.0](https://github.com/gillesclement1/superdb-spatial-extension/commit/ece70fc).

## Construire le moteur expérimental {#building-the-experimental-engine}

On construit le moteur à partir des sources avec `cargo`, l'outil de compilation de Rust. La première compilation
prend quelques minutes.

1. Installez Git, puis Rust (version stable) avec [rustup](https://rustup.rs).
2. Récupérez la branche et compilez `super` :

   ```sh
   git clone --branch spatial-engine https://github.com/gillesclement1/super.git superdb-spatial-engine
   cd superdb-spatial-engine
   cargo build --release -p super
   ```

   La commande produite est `target/release/super`. Placez son dossier en tête de votre `PATH`, ou copiez-la dans un
   dossier de votre `PATH` (`make install-superust` la copie sous le nom `superust`, à côté d'un `super` officiel).
3. Vérifiez-la depuis le dossier `lib/` de ce dépôt. La requête ci-dessous exige les fonctions du moteur ; elle doit
   afficher `84786180.`

   ```sh
   super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
   ```

**Mettre à jour.** La branche suit la branche `main` de SuperDB, et nous la rebasons à chaque évolution de SuperDB.
Mettez-la donc à jour par une réinitialisation (*reset*) plutôt que par une fusion, puis recompilez :

```sh
cd superdb-spatial-engine
git fetch origin
git reset --hard origin/spatial-engine
cargo build --release -p super
```

Chaque correctif accepté par SuperDB est retiré de la branche. Lorsque tous l'auront été, la bibliothèque
fonctionnera avec une version officielle de SuperDB, et cette section sera supprimée. La page [Bancs
d'essai](../benchmarks.md) donne le commit exact sur lequel les mesures ont été prises.

**Lancer les tests.** Le README du dépôt décrit les vérifications. `sh validation/run-all.sh` les lance toutes ;
l'exécuteur de `doc/book-spatial/runner` exécute chaque exemple de ce livre et compare sa sortie à la sortie
attendue.

## Fils d'exécution {#threads}

Le moteur expérimental peut exécuter `values` et `where` sur plusieurs fils d'exécution. Il répartit aussi entre les
fils les valeurs mémoïsées d'une fonction, les morceaux d'une récursion et l'encodage de la sortie BSUP. Ce parallélisme
est désactivé par défaut. La variable d'environnement `SUPER_THREADS` l'active et fixe le nombre de fils : `0` pour un
fil par cœur de processeur, 16 au plus. Même dans ce cas, une requête reste sur un seul fil si ses 2 048 premières
lignes ont pris moins de 2 ms : les petites requêtes ne subissent donc pas le coût du parallélisme. Les résultats sont
identiques à ceux d'un seul fil, et leur ordre aussi, partout où un seul fil donne un ordre défini. Les lignes qui
sortent d'un `fork` ou d'une jointure n'ont pas d'ordre défini, même sur un seul fil : triez-les si l'ordre compte.
`geo_knn`, `geo_knn_others` et `geo_dbscan` trient eux-mêmes leur sortie.

## La bibliothèque {#the-library}

La bibliothèque se compose de fichiers `.spq`, situés dans le dossier `lib/` à côté des sources de ce livre.
Ils peuvent être copiés à n'importe quel emplacement : une requête les inclut par leur chemin, avec l'option `-I` de
`super`.

Les fichiers principaux :

| Fichier | Contenu | Requiert (code) | S'emploie aussi avec |
|---|---|---|---|
| `geo-types.spq` | un type nommé pour chaque type de géométrie (`Point`, …, `GeometryCollection`) ; `geo_typed` et `geo_untyped` entre la forme GeoJSON et la forme typée | | |
| `geo.spq` | géodésie sur l'ellipsoïde WGS 84 : distance, superficie, point sur la surface, rectangle englobant, jointure sur grille | `geo-types.spq` | |
| `geo-rel.spq` | tables d'arêtes et de bandes dans la base de données ; point dans un polygone (`geo_locate`), relations entre polygones (`geo_relate`) | | |
| `geo-area.spq` | arêtes orientées et croisements ; superficie des intersections, longueur dans un polygone | `geo.spq`, `geo-rel.spq` | |
| `geo-de9im.spq` | la matrice DE-9IM des paires de polygones, et les prédicats qui en découlent | `geo-rel.spq` | `geo-area.spq`, dont `geo_prepare_area` remplit les tables qu'il lit |
| `geo-valid.spq` | validité des polygones, avec la raison | `geo-rel.spq` | |
| `geo-simplify.spq` | simplification de Douglas-Peucker des lignes et des couches de polygones | `geo-rel.spq` | |
| `st.spq` | fonctions scalaires aux noms de PostGIS (`st_area`, `st_contains`, …) | `geo-types.spq`, `geo.spq`, `geo-rel.spq` | |
| `st-extra.spq` | d'autres fonctions scalaires aux noms de PostGIS : projections (systèmes du Québec et fuseaux UTM, `st_transform`), entrée WKT, SVG, KML, GML, geohash, transformations affines, référencement linéaire, … | `geo.spq`, `st.spq` (et donc `geo-rel.spq`) | |
| `geoarrow.spq` | entrée GeoParquet (GeoArrow) | `geo-types.spq` | |

Le fichier `lib/DEPENDS` énumère les autres fichiers (superposition, zone tampon, voisins, formats, enveloppes, …)
avec leurs dépendances, et chaque page de référence nomme les fichiers dont elle a besoin.

Incluez chaque fichier requis, directement ou par l'intermédiaire d'un autre ; l'ordre des options `-I` n'a pas
d'importance. Pour les fonctions scalaires de `st.spq`, il faut ainsi inclure
`-I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq`. S'il manque un fichier, l'appel d'une fonction qui en dépend
produit l'erreur « no such function ».

> [!IMPORTANT]
> **Déclarez vos propres constantes entre parenthèses.** `super` concatène les fichiers de `-I` et la requête
> de `-c` dans une seule et même portée ; or, en SuperSQL, un nom déclaré l'emporte sur un champ du même nom. Une
> constante déclarée en tête de requête (`const b = 1`) masque donc aussi le champ `b` à l'intérieur de la
> bibliothèque, et une fonction risque alors de donner une réponse fausse ou d'échouer. Entre parenthèses, la constante
> a sa propre portée : seule votre requête la voit.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const b = st_makeenvelope(0, 0, 1, 1) values st_contains(b, st_point(0.5, 0.5)) )"
```
```mdtest-output
true
```

Sans les parenthèses, la même requête donne `false`.

## Premier essai {#try-it}

Depuis le dossier de la bibliothèque, mesurez un rectangle de 0,1 degré sur 0,1 degré, à la latitude 46,8° :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
La requête renvoie sa superficie, en mètres carrés :
```mdtest-output
84786180.
```
Étape suivante : [Où êtes-vous ?](where-are-you.md)
