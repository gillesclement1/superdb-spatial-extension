# Extension SuperSQL {#supersql-extension}

L'extension est du code SuperSQL : des [fonctions](functions/intro.md) et des
[opérateurs](operators/intro.md) déclarés avec les déclarations
[`fn`](https://superdb.org/super-sql/declarations/functions.html) et
[`op`](https://superdb.org/super-sql/declarations/operators.html) de SuperSQL,
dans les fichiers de la bibliothèque. Elle n'ajoute au langage ni syntaxe ni type
de données : une requête spatiale est une requête SuperSQL qui les appelle.

Cette partie du livre suit la structure de la
[référence de SuperSQL](https://superdb.org/super-sql/intro.html) et
ne documente que ce que l'extension ajoute :
* [Requêtes](queries.md) : comment une requête inclut la bibliothèque, et les deux
  formes de requêtes spatiales, sur des fichiers et sur une base de données ;
* [Types](types.md) : les types des valeurs que l'extension lit et
  écrit, à commencer par les géométries ;
* [Opérateurs](operators/intro.md) : les opérateurs `geo_*`, qui transforment
  des flux de lignes en flux de lignes, sur des couches entières ;
* [Fonctions](functions/intro.md) : les fonctions scalaires `st_*`, nommées d'après
  PostGIS, et les fonctions scalaires auxiliaires `geo_*`.
* [Opérations en plusieurs étapes](multi-step/intro.md) : la superposition de polygones et
  la construction d'anneaux, qui exécutent plusieurs requêtes à l'aide d'un petit script pilote.

Les cinq genres de briques (fonctions scalaires, opérateurs de flux,
jeux de données préparés, opérations en plusieurs étapes, scripts pilotes) sont présentés dans
l'[Introduction](../intro.md#how-it-works).

Il n'y a pas encore de fonctions d'agrégation : SuperSQL ne permet pas de déclarer
d'agrégats définis par l'utilisateur. Pour agréger des géométries (l'union de polygones,
l'étendue d'une couche), on emploie aujourd'hui les agrégats de SuperSQL sur les valeurs que
l'extension calcule, par exemple `min` et `max` des boîtes que donne
[geo_bbox](functions/geo_geometry.md#geo_bbox).

## Noms {#naming}

| Préfixe | Genre | Exemple |
|---|---|---|
| `st_` | fonction scalaire au nom de PostGIS, en minuscules | `st_area(g)` |
| `geo_` | opérateur sur un flux de lignes, ou fonction scalaire auxiliaire | `geo_area`, `geo_bbox(g)` |
| `geo9_` | prédicat sur une matrice DE-9IM | `geo9_touches(im)` |
| `_geo`, `_st` | interne, à ne pas appeler | |

Les noms s'écrivent seulement en minuscules : les fonctions définies par l'utilisateur
de SuperSQL distinguent la casse, et `ST_Area` n'est pas `st_area`.
