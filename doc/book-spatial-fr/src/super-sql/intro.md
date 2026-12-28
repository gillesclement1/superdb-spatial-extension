# Extension SuperSQL {#supersql-extension}

Mon extension spatiale pour SuperDB est écrite en SuperSQL : des [fonctions](functions/intro.md) et des
[opérateurs](operators/intro.md), déclarés dans les fichiers de la bibliothèque avec les déclarations
[`fn`](https://superdb.org/super-sql/declarations/functions.html) et
[`op`](https://superdb.org/super-sql/declarations/operators.html) du langage. L'extension n'ajoute ni syntaxe ni type
de données : une requête spatiale est simplement une requête SuperSQL qui appelle ces fonctions et ces opérateurs.

Cette partie du livre reprend la structure de la [référence de SuperSQL](https://superdb.org/super-sql/intro.html) et
ne documente que ce que l'extension y ajoute :
* [Requêtes](queries.md) : comment une requête inclut la bibliothèque, et les deux formes de requêtes spatiales, sur
  des fichiers et sur une base de données ;
* [Types](types.md) : les types des valeurs que l'extension lit et écrit, à commencer par les géométries ;
* [Opérateurs](operators/intro.md) : les opérateurs `geo_*`, qui transforment des flux de lignes en d'autres flux de
  lignes et traitent des couches entières ;
* [Fonctions](functions/intro.md) : les fonctions scalaires `st_*`, nommées d'après PostGIS, et les fonctions
  scalaires auxiliaires `geo_*` ;
* [Opérations en plusieurs étapes](multi-step/intro.md) : la superposition de polygones et la construction d'anneaux,
  qui enchaînent plusieurs requêtes à l'aide d'un petit script pilote.

L'[Introduction](../intro.md#how-it-works) présente les cinq genres de briques : fonctions scalaires, opérateurs de
flux, jeux de données préparés, opérations en plusieurs étapes et scripts pilotes.

L'extension n'offre pas encore de fonctions d'agrégation, car SuperSQL ne permet pas de déclarer des agrégats définis
par l'utilisateur. Pour agréger des géométries (l'union de polygones, l'emprise d'une couche), on applique pour
l'instant les agrégats de SuperSQL aux valeurs que l'extension calcule, par exemple `min` et `max` sur les boîtes que
renvoie [geo_bbox](functions/geo_geometry.md#geo_bbox).

## Noms {#naming}

| Préfixe | Genre | Exemple |
|---|---|---|
| `st_` | fonction scalaire portant le nom de PostGIS, en minuscules | `st_area(g)` |
| `geo_` | opérateur sur un flux de lignes, ou fonction scalaire auxiliaire | `geo_area`, `geo_bbox(g)` |
| `geo9_` | prédicat sur une matrice DE-9IM | `geo9_touches(im)` |
| `_geo`, `_st` | interne, à ne pas appeler | |

Les noms s'écrivent en minuscules seulement : en SuperSQL, les fonctions définies par l'utilisateur sont sensibles à
la casse, et `ST_Area` n'est pas `st_area`.
