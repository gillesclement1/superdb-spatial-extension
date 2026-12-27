# Introduction {#introduction}

Mon extension spatiale pour SuperDB ajoute le raisonnement spatial à
[SuperSQL](https://superdb.org/super-sql/intro.html).  Elle permet aux développeurs de travailler
avec des lieux, des formes, des distances et des relations géographiques dans le même modèle de
données et le même langage de requête qu'ils utilisent déjà pour leurs autres données.  Par exemple,
vous pouvez trouver la municipalité qui contient un point (une adresse géocodée, disons),
énumérer les bâtiments situés dans une zone inondable ou calculer la distance entre une
école et un parc.  Ce livre présente les notions géospatiales derrière ces opérations et
montre comment les exprimer en SuperSQL.  Aucune expérience des systèmes d'information
géographique (SIG), ni de PostGIS, n'est requise.

Ce livre documente seulement l'extension.  Pour SuperDB lui-même, la commande `super`,
SuperSQL et ses formats de données, consultez la
[documentation de SuperDB](https://superdb.org/).

Les cartes SVG de cette version française restent en anglais pour l'instant ; leurs textes de
remplacement et leurs légendes sont traduits.

## Comment lire ce livre {#how-to-read-this-book}

Cinq portes d'entrée, selon votre besoin ; chacune est une courte liste de lectures, dans
l'ordre.  Où que vous commenciez, [Trouver par tâche](find-by-task.md) mène d'une
question à l'entrée qui y répond.

| Parcours | Pour | À lire, dans l'ordre |
|---|---|---|
| **Une première requête** | essayer l'extension en dix minutes | [Installation](getting-started/install.md), [Où êtes-vous?](getting-started/where-are-you.md), [En bref](getting-started/tldr.md) |
| **Notions spatiales** | les développeurs qui découvrent les données spatiales | [Le géospatial pour les développeurs SuperDB](geospatial/intro.md), ses dix pages, des coordonnées à l'[étude de cas](geospatial/case-study.md), puis [Les données spatiales dans le modèle de données algébrique](adm.md) |
| **Traitement des données spatiales** | lire, vérifier, joindre et construire des couches | [Requêtes](super-sql/queries.md) (sur des fichiers ou sur une base de données), [Préparer et construire](super-sql/preparer/intro.md) avec ses [opérations en plusieurs étapes](super-sql/multi-step/intro.md), [Joindre sur un prédicat spatial](joins.md), puis [Interroger](super-sql/interroger/intro.md) |
| **Analyse spatiale** | les lecteurs qui connaissent les méthodes statistiques | [Statistique spatiale](super-sql/statistiques/intro.md), [Pondérations spatiales](super-sql/statistiques/weights.md), puis la famille de la question ; chaque page nomme son équivalent en R |
| **Référence** | chercher une fonction ou un terme | la [Référence des fonctions](super-sql/functions/intro.md), les [opérateurs](super-sql/operators/intro.md), le [Glossaire](glossary.md) et, si vous connaissez PostGIS, [Différences avec PostGIS](postgis.md) |

Vous découvrez à la fois les données spatiales et la statistique spatiale?  Lisez d'abord **Notions spatiales**,
jusqu'à [Comprendre les distances, les superficies et les unités](geospatial/units.md), puis **Analyse spatiale**.

## Ce qui la distingue {#how-it-differs}

Une base de données spatiale range habituellement une forme dans un type de colonne spécial,
`geometry`, avec ses propres fonctions et son propre genre d'index.
[PostGIS](https://postgis.net/), l'extension spatiale de PostgreSQL, en est
l'exemple le plus connu.  Ce type spécial existe pour de bonnes raisons : la base de données
peut vérifier une forme à l'enregistrement, calculer sur elle avec du code natif rapide (la
bibliothèque GEOS) et tenir, à côté de la table, un arbre de boîtes pour qu'une requête sur
une région ne lise que les lignes proches.

Mon extension spatiale pour SuperDB n'ajoute au moteur ni type de colonne de ce genre, ni
fonction native, ni index spécial.  Elle repose plutôt sur trois idées, que le reste du
livre suit :
* **La géométrie comme donnée.**  Une géométrie est une valeur SuperDB ordinaire : un
  enregistrement GeoJSON, ou les mêmes coordonnées dans une valeur d'un type nommé (`Polygon`,
  `Point`…) que la bibliothèque déclare en SuperSQL.  Son type peut s'écrire, se vérifier
  et s'interroger comme n'importe quel autre (voir
  [Les données spatiales dans le modèle de données algébrique](adm.md)).
* **Le traitement spatial comme requêtes.**  Préparer une couche, joindre deux couches et
  construire de nouveaux polygones sont des pipelines SuperSQL.  Le travail sur des couches
  entières est fait par des opérateurs sur des flux de lignes, si bien que le moteur vectoriel
  traite tous les polygones en bloc ; les fonctions scalaires sont réservées à une géométrie à la fois.
* **Les index spatiaux comme tables.**  Une couche préparée est un ensemble de tables ordinaires
  de clés entières, et les tests spatiaux entre couches sont des jointures sur des clés
  égales (voir [Joindre sur un prédicat spatial](joins.md)).

**Ce que cela signifie en pratique.**  Une couche est un fichier ou une table ordinaire que toute
requête peut lire, filtrer, joindre et écrire, avec sa géométrie à côté de ses autres
champs, et rien à tenir synchronisé avec elle.  Le travail est visible : le
filtre par boîtes, la préparation d'une couche et la jointure sur des clés sont écrits
dans la requête plutôt que choisis par un planificateur.  En contrepartie, une forme n'est pas
vérifiée à l'enregistrement (vérifiez une couche une fois, avec
[geo_validate](super-sql/operators/geo_validate.md)), et certaines opérations
qui tiennent en un seul appel de fonction dans PostGIS demandent ici plusieurs requêtes (les
[opérations en plusieurs étapes](super-sql/multi-step/intro.md)).

Plus d'une centaine de fonctions scalaires portent le nom de leur
[équivalent PostGIS](https://postgis.net/docs/reference.html) (`st_area`,
`st_contains`, `st_distance`, …).  Le nom dit ce que calcule une fonction ; il
ne promet pas tous les comportements de PostGIS.  Par exemple, `st_contains` et
`st_intersects` testent un point contre un point ou un polygone, et deux polygones vont
aux opérateurs conçus pour des couches entières (voir
[Où êtes-vous?](getting-started/where-are-you.md#which-pairs-the-predicates-take)).

## Comment elle fonctionne {#how-it-works}

L'extension est une bibliothèque de
[fonctions](https://superdb.org/super-sql/declarations/functions.html) et
d'[opérateurs](https://superdb.org/super-sql/declarations/operators.html) SuperSQL,
écrite entièrement en SuperSQL, qu'une requête inclut avec `super -I`.  La
bibliothèque elle-même n'a besoin d'aucun code natif, d'aucune bibliothèque géométrique
externe ni de rien à compiler.  Le moteur sur lequel elle tourne est, pour l'instant, une
version expérimentale de SuperDB dotée de fonctions qui ne sont pas encore dans une version
officielle : sur une version officielle, une requête s'arrête sur une erreur `no such function`
(voir [Installation](getting-started/install.md)).

> [!NOTE]
> **Cinq sortes de briques.**  Le livre emploie ces cinq termes partout.  Pour choisir parmi elles :
>
> | Si vous voulez… | Utilisez | Par exemple |
> |---|---|---|
> | calculer sur une géométrie, ou une paire, dans n'importe quelle expression | une **fonction scalaire** (`fn`, surtout `st_*`) : une valeur en entrée, une valeur en sortie | `st_area(geometry)` |
> | appliquer une étape à chaque ligne d'une couche entière, dans un pipeline | un **opérateur de flux** (`op`, `geo_*`) : des lignes en entrée, des lignes en sortie | `geo_point_on_surface` |
> | mettre en relation deux couches entières : quel polygone contient chaque point, quels polygones se touchent | des **jeux de données préparés** : des tables d'une base de données SuperDB qu'un opérateur `geo_prepare*` écrit à partir d'une couche (ses boîtes avec des clés sur une grille, ses arêtes découpées en bandes), lues par les opérateurs qui mettent des couches en relation ; elles jouent le rôle d'un index spatial | `geo_prepare`, puis `geo_locate 'regions'` |
> | obtenir un résultat qu'aucune requête seule ne calcule : superposition de polygones, zones tampons, construction de polygones, réparation | une **opération en plusieurs étapes** : plusieurs requêtes l'une après l'autre, chacune lisant les tables que la précédente a chargées | les étapes de `geo_overlay` |
> | lancer une opération en plusieurs étapes, ou une tâche plus longue (géocodage, k-moyennes), avec une seule commande | un **script pilote**, un script shell sous `scripts/` | `sh scripts/geo-overlay.sh intersection A B OUTPUT` |

La superficie d'un carré de 0,1 degré, en mètres carrés :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

Pour l'essayer, commencez par [Premiers pas](getting-started/intro.md).  La comparaison
avec PostGIS, fonction par fonction, se trouve dans
[Différences avec PostGIS](postgis.md).

>[!NOTE]
> L'extension est un prototype fonctionnel.  Elle ne fait pas partie de SuperDB, et ses
> noms et ses signatures peuvent encore changer.

## Orientations futures {#future-directions}

Voici des orientations possibles, et non des engagements ; aucune n'est offerte
aujourd'hui :
* **un terrain d'essai** qui exécute les exemples dans un navigateur, ce qui demanderait une
  compilation WebAssembly de SuperDB qui inclut la bibliothèque ;
* **plus de projections** dans `st_transform`, ajoutées progressivement par ordre de priorité ; pour en demander une, ouvrez un
  signalement (*issue*) sur le dépôt (voir [Projections prises en charge](super-sql/functions/st_transform.md#supported-projections)) ;
* **un `and` à court-circuit dans SuperDB**, proposé à l'équipe de SuperDB, qui
  rendrait la forme la plus simple d'une jointure filtrée aussi économique que la
  forme conditionnelle (voir [Joindre sur un prédicat spatial](joins.md#which-form-to-use)).
