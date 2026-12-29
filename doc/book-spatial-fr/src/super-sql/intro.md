# Extension SuperSQL {#supersql-extension}

L'extension spatiale pour SuperDB est écrite en SuperSQL. Elle se compose de [fonctions](functions/intro.md) et
d'[opérateurs](operators/intro.md), définis dans les fichiers de la bibliothèque au moyen des déclarations
[`fn`](https://superdb.org/super-sql/declarations/functions.html) et
[`op`](https://superdb.org/super-sql/declarations/operators.html) du langage. L'extension n'ajoute ni syntaxe ni type
de données au moteur : une requête spatiale est une requête SuperSQL ordinaire qui appelle ces fonctions et ces
opérateurs.

Cette partie du livre suit la structure de la [référence de SuperSQL](https://superdb.org/super-sql/intro.html) et ne
documente que les éléments que l'extension y ajoute :
* [Requêtes](queries.md) : l'inclusion de la bibliothèque dans une requête, et les deux formes de requêtes spatiales,
  sur des fichiers et sur une base de données ;
* [Types](types.md) : les types des valeurs que l'extension lit et produit, à commencer par les géométries ;
* [Opérateurs](operators/intro.md) : les opérateurs de flux `geo_*`, qui transforment un flux de lignes en un autre
  flux de lignes et traitent des couches entières ;
* [Fonctions](functions/intro.md) : les fonctions scalaires `st_*`, nommées d'après leur équivalent PostGIS, et les
  fonctions scalaires auxiliaires `geo_*` ;
* [Opérations en plusieurs étapes](multi-step/intro.md) : la superposition spatiale de polygones et la construction
  d'anneaux, qui enchaînent plusieurs requêtes sous le contrôle d'un court script de pilotage.

L'[Introduction](../intro.md#how-it-works) présente les cinq composants fondamentaux : fonctions scalaires, opérateurs
de flux, jeux de données préparés, opérations en plusieurs étapes et scripts de pilotage.

**Limite actuelle.** L'extension n'offre pas encore de fonctions d'agrégation, car SuperSQL ne permet pas de déclarer
des agrégats définis par l'utilisateur. Pour agréger des géométries (union de polygones, emprise d'une couche), on
applique pour l'instant les agrégats de SuperSQL aux valeurs que l'extension calcule, par exemple `min` et `max` aux
rectangles englobants que renvoie [spatial.bbox](functions/geo_geometry.md#geo_bbox).

## Noms {#naming}

| Préfixe | Genre | Exemple |
|---|---|---|
| `st_` | fonction scalaire portant le nom de son équivalent PostGIS, en minuscules | `spatial.area(g)` |
| `geo_` | opérateur de flux, ou fonction scalaire auxiliaire | `spatial.areas`, `spatial.bbox(g)` |
| `geo9_` | prédicat évalué sur une matrice DE-9IM | `spatial.im_touches(im)` |
| `_geo`, `_st` | élément interne, à ne pas appeler directement | |

Les noms s'écrivent uniquement en minuscules : en SuperSQL, les noms des fonctions définies par l'utilisateur sont
sensibles à la casse, et `ST_Area` ne désigne pas `spatial.area`.
