# Installation {#installation}

>[!WARNING]
> **Prototype 3.0.** Ce livre présente l'extension sous la forme de deux packages SuperSQL, `spatial` et `postgis`,
> qu'une requête charge avec `import`. Les packages et les imports viennent d'une demande de tirage (*pull request*)
> à SuperDB, [superdb/super#7807](https://github.com/superdb/super/pull/7807), **qui n'est pas encore fusionnée** :
> d'ici là, il faut compiler SuperDB à partir de cette demande. Les noms et les étapes peuvent encore changer. La
> version stable, 2.x, charge ses fichiers avec `-I` et a [son propre livre](https://gillesclement1.github.io/superdb-spatial-extension/fr/).

L'installation comprend deux éléments : une commande `super` de SuperDB qui connaît les packages, et les packages
eux-mêmes.

## SuperDB avec les packages (temporaire) {#superdb-with-packages-temporary}

Les packages et les imports se trouvent dans la demande [#7807](https://github.com/superdb/super/pull/7807), dans le
moteur Go de SuperDB. Tant qu'elle n'est ni fusionnée ni publiée, compilez `super` à partir de celle-ci ; il vous faut
[Go](https://go.dev/dl/) (la version qu'indique son `go.mod`) et Git :

```sh
git clone https://github.com/superdb/super.git superdb-packages
cd superdb-packages
git fetch origin pull/7807/head:pr-7807
git checkout pr-7807
go build -o super ./cmd/super
```

Placez `./super` en tête de votre `PATH`. Si `super get -h` répond, vous avez la bonne compilation.

>[!IMPORTANT]
> Cette étape est temporaire, et cette compilation ne suffit pas encore à toute l'extension :
> - La bibliothèque s'appuie aussi sur des fonctions d'un moteur Rust expérimental (`reduce`, `pairs`, `map` avec
>   arguments ; voir [La voie actuelle](#the-current-way-2x-with--i) plus bas), et le moteur Go de la demande
>   s'arrête sur les types nommés des géométries. Avec cette compilation, `super get`, `import` et les fonctions qui
>   n'ont besoin ni des uns ni des autres (comme `spatial.norm_cdf` ou les constantes) fonctionnent ; la plupart des
>   fonctions géométriques, pas encore.
> - La branche `main` de SuperDB est depuis passée au moteur Rust, qui n'a pas encore d'imports. Quand il en aura,
>   les packages y fonctionneront sans changer vos requêtes, et cette section disparaîtra.

## Installer les packages {#installing-the-packages}

`super get` installe un package à partir d'un dossier d'un dépôt GitHub, à une branche, une étiquette (*tag*) ou un
commit. Le package `spatial` est à la racine du dépôt, le package `postgis` dans son dossier `postgis/` ; `@package`
désigne la branche du prototype :

```sh
super get github.com/gillesclement1/superdb-spatial-extension@package
super get github.com/gillesclement1/superdb-spatial-extension/postgis@package
```
```
spatial@3.0.0 installed from github.com/gillesclement1/superdb-spatial-extension@package
postgis@3.0.0 installed from github.com/gillesclement1/superdb-spatial-extension/postgis@package
```

Installez `spatial` d'abord : `postgis` l'importe, et `super get` vérifie que les packages qu'importe un package sont
déjà installés. `super pkg list` énumère les packages installés ; `super pkg rm` en retire un.

À noter :
- `super get` lit GitHub par son API REST, sans `git`. Il copie le dossier entier, environ 19 Mo pour `spatial` (le
  livre et les données d'essai suivent). Si GitHub refuse la demande à cause de sa limite de débit, définissez
  `GITHUB_TOKEN` avec un jeton à vous.
- Depuis un clone du dépôt sur la branche `package`, installez plutôt les dossiers locaux (`super get ./`, puis
  `super get ./postgis`), ou liez-les avec `-link` : une modification prend alors effet sans réinstallation.
- Les packages vont dans `~/.super/packages`, ou dans `$SUPER_HOME/packages`.

## Les employer {#using-them}

Une requête importe le package, puis nomme ses membres avec le préfixe `spatial.` :

```mdtest-command
super -s -c "import spatial values round(spatial.area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

C'est la superficie, en mètres carrés, d'un rectangle de 0,1 degré sur 0,1 degré à la latitude 46,8°. Les opérateurs
traitent des couches entières de la même façon :

```sh
super -s -c "import spatial values {pid:name, geometry} | spatial.areas | values {name:pid, km2:a / 1e6}" areas.json
```

Le package `postgis` conserve les noms de PostGIS (`st_area`, `st_contains`, …) par-dessus `spatial`. Importez aussi
`spatial` quand la requête nomme un type ou une fonction sans équivalent `st_*` :

```mdtest-command
super -s -c "import postgis import spatial values round(postgis.st_area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

Un alias raccourcit le préfixe (`import spatial as s`, puis `s.area(…)`) ; un chemin importe un package sans
l'installer (`import "./superdb-spatial-extension"`). La page [Les deux packages](packages.md) énumère les membres
et donne le nouveau nom de chaque nom de la 2.x.

Un package a sa propre portée : vos déclarations n'atteignent pas celles du package. La règle de la 2.x avec `-I`,
« déclarez vos propres constantes entre parenthèses », n'a donc plus lieu d'être avec `import` :

```sh
super -s -c "import spatial const b = spatial.makeenvelope(0, 0, 1, 1) values spatial.contains(b, spatial.point(0.5, 0.5))"
# true
```

Étape suivante : [Où êtes-vous ?](where-are-you.md)

## La voie actuelle : la 2.x avec `-I` {#the-current-way-2x-with--i}

Tant que le moteur Rust de SuperDB n'a pas d'imports, c'est la version 2.x, sur la branche `main` du dépôt, qui
exécute toutes les requêtes de ce livre, avec le moteur expérimental décrit ci-dessous. Ses fichiers s'incluent avec
l'option `-I` de `super`, et ses noms portent des préfixes au lieu d'un package (`st_area`, `geo_knn`, … ; voir la
[correspondance des noms](packages.md#from-2x-names-to-30-names)). Son livre, à l'adresse habituelle, la décrit :
[Installation (2.x)](https://gillesclement1.github.io/superdb-spatial-extension/fr/getting-started/install.html).

### Construire le moteur expérimental {#building-the-experimental-engine}

Le moteur se compile à partir des sources avec `cargo`, l'outil de Rust ; la première compilation prend quelques
minutes.

1. Installez Rust (version stable) avec [rustup](https://rustup.rs), ainsi que Git.
2. Récupérez la branche et compilez `super` :

   ```sh
   git clone --branch spatial-engine https://github.com/gillesclement1/super.git superdb-spatial-engine
   cd superdb-spatial-engine
   cargo build --release -p super
   ```

   La commande produite est `target/release/super`. Placez-la en tête de votre `PATH`, ou copiez-la dans un dossier de
   votre `PATH` (`make install-superust` la copie sous le nom `superust`, à côté d'un `super` officiel).

Les correctifs de la branche (`pack`, `unpack`, `range`, `map` avec arguments, `map_at`, `reverse`, `pairs` et
`reduce`) sont proposés à SuperDB ([superdb/super#7879](https://github.com/superdb/super/issues/7879)). Sur une
compilation officielle, une requête qui appelle l'une de ces fonctions s'arrête dès la compilation, sur une erreur
`no such function` : elle ne produit jamais de résultat faux.

**Mise à jour.** La branche suit la branche `main` de SuperDB et est rebasée chaque fois que SuperDB évolue : mettez-la
à jour par une réinitialisation (*reset*) plutôt que par une fusion, puis recompilez :

```sh
cd superdb-spatial-engine
git fetch origin
git reset --hard origin/spatial-engine
cargo build --release -p super
```

### Fils d'exécution {#threads}

Le moteur expérimental peut exécuter `values` et `where` sur plusieurs fils d'exécution (*threads*) ; il répartit aussi
les valeurs qu'une fonction garde en mémoire (*memo*), les morceaux d'une récursion et l'encodage de la sortie BSUP.
Cette option est désactivée par défaut : la variable d'environnement `SUPER_THREADS` l'active et fixe le nombre de fils
(`0` pour un fil par cœur de processeur, 16 au plus). Même activée, une requête reste sur un seul fil lorsque ses
2 048 premières lignes ont pris moins de 2 ms : les petites requêtes n'en paient pas le prix. Les résultats sont les
mêmes que sur un seul fil, dans le même ordre partout où un seul fil donne un ordre défini. Les lignes qui sortent d'un
`fork` ou d'une jointure n'ont pas d'ordre défini, même sur un seul fil : triez-les quand l'ordre compte.
`spatial.knn`, `spatial.knn_others` et `spatial.dbscan` trient eux-mêmes leur sortie.

## La bibliothèque {#the-library}

Les packages se composent des fichiers `.spq` du dossier `lib/`, à côté des sources de ce livre. Le manifeste
`package.sup`, à la racine du dépôt, les énumère : avec `import spatial`, ils forment une seule portée, et vous n'avez
plus à choisir de fichiers. Chaque page de référence nomme encore le fichier qui définit une fonction, sous
« Bibliothèque : ».

Les fichiers principaux :

| Fichier | Contenu | Requiert (code) | S'emploie aussi avec |
|---|---|---|---|
| `geo-types.spq` | un type nommé pour chaque type de géométrie (`spatial.Point`, …, `spatial.GeometryCollection`) ; `spatial.typed` et `spatial.untyped` entre la forme GeoJSON et la forme typée | | |
| `geo.spq` | géodésie sur l'ellipsoïde WGS 84 : distance, superficie, point sur la surface, rectangle englobant, jointure sur grille | `geo-types.spq` | |
| `geo-rel.spq` | tables d'arêtes et de bandes dans la base de données ; point dans un polygone (`spatial.locate`), relations entre polygones (`spatial.relate`) | | |
| `geo-area.spq` | arêtes orientées et croisements ; superficie des intersections, longueur dans un polygone | `geo.spq`, `geo-rel.spq` | |
| `geo-de9im.spq` | la matrice DE-9IM des paires de polygones, et les prédicats qui en découlent | `geo-rel.spq` | `geo-area.spq`, dont `spatial.prepare_area` remplit les tables qu'il lit |
| `geo-valid.spq` | validité des polygones, avec la raison | `geo-rel.spq` | |
| `geo-simplify.spq` | simplification de Douglas-Peucker des lignes et des couches de polygones | `geo-rel.spq` | |
| `st.spq` | fonctions scalaires calquées sur PostGIS (`spatial.area`, `spatial.contains`, …) | `geo-types.spq`, `geo.spq`, `geo-rel.spq` | |
| `st-extra.spq` | d'autres fonctions scalaires calquées sur PostGIS : projections (systèmes du Québec et fuseaux UTM, `spatial.transform`), entrée WKT, SVG, KML, GML, geohash, transformations affines, référencement linéaire, … | `geo.spq`, `st.spq` (et donc `geo-rel.spq`) | |
| `geoarrow.spq` | entrée GeoParquet (GeoArrow) | `geo-types.spq` | |

Le fichier `lib/DEPENDS` énumère les autres fichiers (superposition, zone tampon, voisins, formats, enveloppes, …)
avec leurs dépendances.

**Comment les exemples de ce livre sont vérifiés.** Chaque exemple est exécuté et sa sortie comparée, sur le moteur
Rust expérimental, au moyen d'un petit émulateur d'`import` qui inclut avec `-I` les fichiers du manifeste : la même
portée unique qu'un package. Seuls les noms des types lui échappent ; il les écrit donc comme un package
(`spatial.Point`). Le véritable essai viendra quand le moteur Rust aura les imports.
