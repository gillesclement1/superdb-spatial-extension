# Les données spatiales dans le modèle de données algébrique {#spatial-data-in-the-algebraic-data-model}

SuperDB repose sur le [modèle de données algébrique](https://superdb.org/adm.html)
(ADM, pour *algebraic data model*) : un système de types unique, dans lequel une ligne relationnelle (un
enregistrement, c'est-à-dire un type produit) et une valeur JSON (un type somme) ne sont que deux cas particuliers
([Enter Algebraic Data](https://superdb.org/adm.html#enter-algebraic-data)). Ce chapitre montre ce que l'ADM apporte
aux données spatiales, à travers les trois principes de l'extension : la géométrie est une donnée, le traitement
spatial est une requête, un index spatial est une table. Il se termine par une comparaison avec l'architecture de la
plupart des bases de données spatiales. Chaque section renvoie à la partie correspondante du livre de SuperDB. Si
l'ADM est nouveau pour vous, lisez d'abord [son chapitre](https://superdb.org/adm.html).

## La géométrie comme donnée {#geometry-as-data}

Un point dans la ville de Québec, écrit en GeoJSON :
```
{"type":"Point","coordinates":[-71.2,46.8]}
```
L'extension n'ajoute aucun type géométrique au moteur. Lue à partir d'un fichier, une géométrie est un objet
[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946) que SuperDB traite comme un
[enregistrement](https://superdb.org/super-sql/types/record.html) ordinaire. Son type est un type d'enregistrement
ordinaire, que SuperDB infère, affiche et vérifie comme n'importe quel autre
([typeof](https://superdb.org/super-sql/functions/types/typeof.html) le renvoie sous la forme d'une
[valeur de type](https://superdb.org/super-sql/types/type.html)). Depuis la 2.0, la bibliothèque déclare aussi en
SuperSQL un type nommé par genre de géométrie, pour la forme typée (voir [L'étiquette et le type](#the-tag-and-the-type)).
Voici le point, une ligne, un polygone et leurs formes multiples :

```mdtest-input geometries.json
{"type":"Point","coordinates":[-71.2,46.8]}
{"type":"MultiPoint","coordinates":[[-71.2,46.8],[-71.1,46.9]]}
{"type":"LineString","coordinates":[[-71.2,46.8],[-71.1,46.9]]}
{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}
{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]]}
```
```mdtest-command
super -s -c "values typeof(this)" geometries.json
```
```mdtest-output
<{type:string,coordinates:[float64]}>
<{type:string,coordinates:[[float64]]}>
<{type:string,coordinates:[[float64]]}>
<{type:string,coordinates:[[[float64]]]}>
<{type:string,coordinates:[[[[float64]]]]}>
```

La profondeur des tableaux de coordonnées fait partie du type : un point contient une position ; une ligne, un
tableau de positions ; un polygone, un tableau d'anneaux ; un multipolygone, un tableau de polygones. Les
[tableaux](https://superdb.org/super-sql/types/array.html) s'imbriquent selon la structure de la géométrie qu'ils
décrivent, et cette structure est entièrement accessible au langage.

### Une couche est une collection de types {#a-layer-is-a-collection-of-types}

Dans l'ADM, une collection n'a pas besoin d'un type unique
([Types, Not Tables](https://superdb.org/adm.html#types-not-tables)). Une couche qui mêle points, lignes et polygones
contient simplement des valeurs de plusieurs types. SuperDB l'enregistre telle quelle, sans type de colonne commun
et sans valeurs de remplissage :

```mdtest-command
super -s -c "aggregate count() by t:=typeof(coordinates) | sort t" geometries.json
```
```mdtest-output
{t:<[float64]>,count:1}
{t:<[[float64]]>,count:2}
{t:<[[[float64]]]>,count:1}
{t:<[[[[float64]]]]>,count:1}
```

Le compte de 2 regroupe le MultiPoint et le LineString : tous deux sont des tableaux de positions et partagent donc
le même type (voir [L'étiquette et le type](#the-tag-and-the-type)). La requête compte des formes de tableaux, et non
des genres de géométrie.

Pour le stockage en colonnes et la vérification des types, SuperDB fusionne ces types en un seul, qui décrit toute la
couche, comme le fait le chapitre sur l'ADM avec ses formes ([Shapes in SuperDB](https://superdb.org/adm.html#shapes-in-superdb),
[Type Fusion](https://superdb.org/super-sql/type-fusion.html),
l'opérateur [fuse](https://superdb.org/super-sql/operators/fuse.html)) :

```mdtest-command
super -s -c "aggregate fuse(this)" geometries.json
```
```mdtest-output
<{type:string,coordinates:[float64|[float64|[float64|[float64]]]]}>
```

Le type fusionné est une [union](https://superdb.org/super-sql/types/union.html) à chaque niveau d'imbrication. La
fusion est inversible : chaque géométrie conserve son propre type et peut être restituée à l'identique.
L'inférence de schéma d'un système relationnel, à l'inverse, ne permet pas cette opération inverse.

### Accès aux parties d'une géométrie par les opérateurs ordinaires {#parts-are-reached-with-ordinary-operators}

Les opérateurs ordinaires de SuperSQL donnent accès aux parties d'une géométrie :
les expressions [point](https://superdb.org/super-sql/expressions/dot.html),
[indice](https://superdb.org/super-sql/expressions/index.html) et
[tranche](https://superdb.org/super-sql/expressions/slices.html),
et [unnest](https://superdb.org/super-sql/operators/unnest.html) là où
PostGIS a `ST_Dump` ou `ST_DumpRings` (en SQL, une jointure latérale :
[Unnest Instead of Lateral Joins](https://superdb.org/adm.html#unnest-instead-of-lateral-joins)).
Considérons un carré comportant un trou carré, et comptons les points de chacun de ses anneaux, en commençant par
l'anneau extérieur :

```mdtest-input holed.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[4,0],[4,4],[0,4],[0,0]],[[1,1],[1,2],[2,2],[2,1],[1,1]]]}}
```
```mdtest-command
super -s -c "from holed.json | unnest ring:=geometry.coordinates with fid | values {fid, points:len(ring)}"
```
```mdtest-output
{fid:1,points:5}
{fid:1,points:5}
```

Chaque anneau répète sa première position pour se fermer : un anneau carré compte donc 5 points. L'anneau
extérieur est produit en premier uniquement parce que `unnest` respecte l'ordre du tableau et que GeoJSON place cet
anneau en tête. Dans un MultiPolygon, `geometry.coordinates` contient des polygones et non des anneaux ; un second
`unnest` est alors nécessaire.

### Les erreurs sont des valeurs {#errors-are-values}

Une fonction qui reçoit une valeur qu'elle ne sait pas traiter ne renvoie pas `NULL`, mais une
[erreur](https://superdb.org/super-sql/types/error.html) de première classe, qui contient la valeur fautive. L'erreur
est transmise avec les données, et une requête peut la détecter avec
[is_error](https://superdb.org/super-sql/functions/errors/is_error.html) ou
[has_error](https://superdb.org/super-sql/functions/errors/has_error.html)
(voir [Error Functions](https://superdb.org/super-sql/functions/errors/intro.html)) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_npoints({type:'Circle',coordinates:[-71.2,46.8],radius:100})"
```
```mdtest-output
error({message:"geo_typed: unknown geometry type",on:{type:"Circle",coordinates:[-71.2,46.8],radius:100}})
```

L'erreur en indique la cause, et son champ `on` contient le cercle lui-même. Chaque fonction lit son argument au moyen
de `geo_typed` (voir [Requêtes sur les géométries typées](super-sql/typed-geometries.md)) : une valeur qui n'est pas
une géométrie valide produit donc l'erreur de `geo_typed`, la même pour toutes les fonctions. Un null produit
`"st: null geometry"`. Une géométrie vide produit `"st: empty geometry"` quand la fonction n'a aucune valeur à rendre
(le rectangle englobant ou la distance d'une géométrie vide, par exemple). Un sous-type incorrect, une géométrie vide
et une valeur absente demeurent ainsi distincts.

### Des coordonnées exactes {#exact-coordinates}

Comme l'exige GeoJSON, les coordonnées sont la longitude et la latitude en degrés (WGS 84) : il n'y a pas de SRID
(`st_transform` convertit vers les systèmes projetés et à partir d'eux ; voir [Dans quel système est une géométrie ?](geospatial/coordinates.md#which-system-is-a-geometry-in)).
Ce sont des [nombres float64](https://superdb.org/super-sql/types/numbers.html) ordinaires de la base de données.
Pour chaque test de position (de quel côté d'une arête se trouve un point, deux arêtes se croisent-elles), l'extension
les arrondit à une grille de 1e-7 degré et calcule avec des entiers `int64`. Un pas de cette grille vaut 1,1 cm du
nord au sud, et moins d'est en ouest loin de l'équateur : 0,76 cm à 46,8° N. Sur les coordonnées arrondies, les tests
sont exacts : un point situé sur une frontière est déclaré sur la frontière, alors que la virgule flottante binaire
pourrait le placer d'un côté ou de l'autre. L'arrondi déplace lui-même une position d'au plus un demi-pas : un point
situé à 3 mm à l'intérieur d'une frontière peut donc être déclaré sur elle. Les mesures (superficies, longueurs,
distances) se calculent en `float64` sur l'ellipsoïde WGS 84, ou dans le plan pour les coordonnées projetées (voir [Mesurer sur une Terre courbe](geospatial/measuring.md)).

## Le traitement spatial comme requête {#spatial-processing-as-queries}

Une question spatiale s'exprime par une requête SuperSQL : celle-ci lit des couches, les joint et écrit le résultat
au moyen des opérateurs ordinaires du langage.

Comme toute autre donnée, une couche se lit et s'écrit en JSON, en CSV, en Parquet ou en
[BSUP](https://superdb.org/formats/bsup.html)
([Input](https://superdb.org/command/input.html),
[Output](https://superdb.org/command/output.html)) : GeoJSON sert de format d'entrée et de sortie, et l'extension convertit le
[GeoParquet](super-sql/operators/geo_geoarrow.md) à l'entrée.

### Valeur absente et valeur nulle {#missing-is-not-null}

Un point situé hors de toute région et une région dont le nom est inconnu constituent deux situations différentes.
Le `LEFT JOIN` de SQL représente pourtant les deux cas par `NULL`. En SuperSQL, une ligne sans correspondance ne
comporte simplement pas de champ `right`, et la requête détermine le traitement à appliquer ([Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition),
[No NULL Surprises](https://superdb.org/adm.html#no-null-surprises),
[None and Missing](https://superdb.org/super-sql/types/none.html),
[ok](https://superdb.org/super-sql/functions/generics/ok.html)). Soit deux carrés, West (ouest) et East (est), et trois points, dont un est situé hors des deux :

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"fid":2,"name":"East","geometry":{"type":"Polygon","coordinates":[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]}}
```
```mdtest-input points.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.15,"lat":46.95}
{"pid":3,"lon":-71.12,"lat":46.81}
```
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/points.json'
  | left join (from '$HOME/regions.json') on st_contains(right.geometry, st_point(left.lon, left.lat))
  | values {pid:left.pid, region:right.name.ok() ?? 'outside'}
  | sort pid"
```
```mdtest-output
{pid:1,region:"West"}
{pid:2,region:"outside"}
{pid:3,region:"East"}
```

Le point 2 se trouve au nord des deux carrés (latitude 46,95, au-delà de 46,9) : sa ligne ne comporte donc pas de
champ `right`, et la requête lui attribue l'étiquette « outside ». `st_contains` exclut la frontière : un point situé sur le méridien
commun -71,2 serait lui aussi « outside », alors que `st_intersects` l'associerait aux deux carrés, en deux lignes.

La jointure produit un enregistrement à deux champs, `left` et `right`, et non une seule ligne large : le point et
la
région conservent chacun leur type, et la géométrie de la région n'est jamais répartie dans les colonnes du point.
(Un prédicat scalaire dans `on` produit une boucle imbriquée, qui convient aux petites entrées ; pour des couches
entières, voir [Joindre sur un prédicat spatial](joins.md).)

## Les index spatiaux comme tables {#spatial-indexes-as-tables}

Les structures que l'extension calcule à partir des géométries sont, elles aussi, des valeurs. Les tables qui jouent
le rôle d'un index spatial (arêtes, bandes, rectangles englobants ; voir [geo_prepare](super-sql/operators/geo_prepare.md)) sont des
[tables](https://superdb.org/database/intro.html) ordinaires de la base de données. Elles contiennent des
enregistrements à coordonnées entières, que toute requête peut lire, et les prédicats deviennent des jointures sur
leurs clés ([join](https://superdb.org/super-sql/operators/join.html),
[JOIN in SQL](https://superdb.org/super-sql/sql/join.html)). Il n'existe aucune méthode d'accès particulière à apprendre, et
aucune de ces structures n'échappe aux requêtes. L'index approximatif qu'exige un filtrage par rectangle englobant
repose sur le même principe : un rectangle englobant enregistré dans chaque géométrie, un ordre de tri et les cartes de
zones (*zone maps*) du stockage (voir
[L'indexation spatiale à la manière de l'ADM](spatial-indexing.md)).

## L'étiquette et le type {#the-tag-and-the-type}

La première sortie ci-dessus révèle une limite de GeoJSON : un MultiPoint et un LineString ont le même type
d'enregistrement, tout comme un MultiLineString et un Polygon. Leur structure ne suffit pas à les distinguer. C'est
pourquoi GeoJSON inscrit le genre de géométrie dans un champ `type`, sous forme de chaîne. C'est la convention du champ `"type"`
des formes du chapitre sur l'ADM, l'une de celles qu'emploient les applications pour écrire en JSON l'étiquette d'un
type somme
([The Algebraic Boomerang](https://superdb.org/adm.html#the-algebraic-boomerang)).
À l'entrée GeoJSON, l'extension lit ce champ, comme tout logiciel qui lit le GeoJSON.

L'ADM offre une meilleure place à cette information : le type lui-même. Un
[type nommé](https://superdb.org/super-sql/types/named.html) par genre de
géométrie (déclaré par une [déclaration de type](https://superdb.org/super-sql/declarations/types.html))
intègre le genre au type de la valeur : SuperDB le connaît alors sans avoir à lire de chaîne. [cast](https://superdb.org/super-sql/functions/types/cast.html)
donne à une valeur son type nommé, et
[nameof](https://superdb.org/super-sql/functions/types/nameof.html) le
relit :

```mdtest-command
super -s -c "
type MultiPoint = {type:string,coordinates:[[float64]]}
type LineString = {type:string,coordinates:[[float64]]}
where type in ['MultiPoint','LineString']
| values case type when 'MultiPoint' then cast(this, <MultiPoint>) else cast(this, <LineString>) end
| values {kind: nameof(this), t: typeof(this)}" geometries.json
```
```mdtest-output
type MultiPoint={type:string,coordinates:[[float64]]}
{kind:"MultiPoint",t:<MultiPoint>}
type LineString={type:string,coordinates:[[float64]]}
{kind:"LineString",t:<LineString>}
```

`-s` affiche la définition d'un type nommé avant sa première valeur. Le `cast` vérifie la structure, mais pas
l'étiquette : un MultiPoint converti en `<LineString>` passe lui aussi, puisque les deux types sont identiques. Le nom
n'est donc correct que si l'expression `case` qui l'a attribué l'est.

Une fois le genre inscrit dans le type, le champ `type` devient superflu. Chaque variante peut se réduire à ses
coordonnées, et la requête effectue l'aiguillage d'après le nom du type plutôt que d'après une chaîne contenue dans les
données :

```mdtest-command
super -s -c '
type Point = {coordinates:[float64]}
type LineString = {coordinates:[[float64]]}
type Polygon = {coordinates:[[[float64]]]}
where type in ["Point","LineString","Polygon"]
| values case type when "Point" then cast({coordinates}, <Point>)
                   when "LineString" then cast({coordinates}, <LineString>)
                   else cast({coordinates}, <Polygon>) end
| values {kind:nameof(this),
          vertices:case nameof(this) when "Point" then 1
                                     when "LineString" then len(coordinates)
                                     else len(coordinates[0]) end}' geometries.json
```
```mdtest-output
{kind:"Point",vertices:1}
{kind:"LineString",vertices:2}
{kind:"Polygon",vertices:4}
```

Le polygone compte 4 sommets, car son anneau, un triangle, répète sa première position pour se fermer. Le `where`
écarte le MultiPoint et le MultiPolygon : chaque genre présent dans une couche exige sa propre variante.

Une couche ainsi typée à l'entrée devient une somme de variantes nommées, `Point|LineString|Polygon|…`, soit
exactement la forme pour laquelle l'ADM est conçu. Dans les termes du chapitre sur l'ADM, c'est l'`enum` Rust des
géométries, avec une variante par genre
([Unions](https://superdb.org/super-sql/types/union.html),
[aiguillage sur une union](https://superdb.org/super-sql/types/union.html#union-dispatch),
[sum_type](https://superdb.org/super-sql/functions/types/sum_type.html)).
Depuis la version 2.0, l'extension emploie des types nommés, déclarés dans `geo-types.spq`, sans champ `type`. Elle
lit encore l'étiquette `type` de l'entrée GeoJSON, mais une seule fois, pour typer la valeur (voir
[Requêtes sur les géométries typées](super-sql/typed-geometries.md) et
[Migrer vers la 2.0](migration-2.0.md)).

## Comparaison : le frankentype spatial {#comparison-the-spatial-frankentype}

Le livre de SuperDB part d'un constat sur le JSON dans les bases de données relationnelles : SQL a absorbé le JSON
sous la forme d'un type de colonne doté de son propre système de types, et les deux systèmes ne se sont jamais
véritablement accordés
([The Mismatch](https://superdb.org/adm.html#the-mismatch)). SuperDB appelle cet assemblage un
[_frankentype_](https://superdb.org/adm.html#the-frankentype). Les données spatiales en sont le plus ancien exemple.

Presque toutes les bases de données qui gèrent la géométrie procèdent de la même façon : elles définissent un type de
données spécialisé, `geometry` (PostGIS, SQL Server, MySQL et d'autres),
`SDO_GEOMETRY` (Oracle) ou `GEOGRAPHY` (BigQuery, Snowflake), qui renferme un second système de types complet :
* **ses propres sous-types** : Point, LineString, Polygon, leurs formes Multi et
  GeometryCollection, avec ou sans les dimensions Z et M ;
* **ses propres métadonnées** : un SRID, qui indique comment lire les coordonnées ;
* **sa propre sérialisation** : WKB et WKT, avec EWKB et EWKT pour le SRID ;
* **ses propres fonctions** : plusieurs centaines de fonctions `ST_*`, souvent en
  double, une fois pour `geometry` et une fois pour `geography` ;
* **son propre index** : une méthode d'accès GiST ou R-tree, construite pour ce seul type.

Une table de régions se déclare alors ainsi :
```sql
CREATE TABLE regions (code TEXT, name TEXT, geom geometry(MultiPolygon, 4326))
```
Exprimée comme un type
([Relational Schema as a Type](https://superdb.org/adm.html#relational-schema-as-a-type)),
une ligne de cette table s'écrit :
```
{code:string,name:string,geom:geometry}
```
La partie extérieure relève de SQL. Le `geometry` qu'elle contient reste opaque pour SQL, et l'on retrouve chacun
des défauts du frankentype JSON :
* **le vérificateur de types ne voit pas à l'intérieur.** Le modificateur de type
  `geometry(MultiPolygon, 4326)` est une contrainte vérifiée à l'insertion, et non un type sur lequel le langage
  raisonne : une expression renvoie simplement `geometry`, et rien ne garantit qu'une fonction reçoit un polygone
  plutôt qu'une ligne ;
* **le sous-type est une chaîne.** Pour connaître la nature d'une valeur, la requête appelle
  `ST_GeometryType(geom)` et compare la réponse à `'ST_Polygon'`. Pour atteindre les parties, elle appelle `ST_Dump`,
  `ST_GeometryN` ou `ST_ExteriorRing`, un langage de chemins à part ;
* **deux modèles exigent des conversions.** Pour passer des mesures planaires aux mesures géodésiques, il faut convertir
  vers un autre frankentype, `geom::geography`, qui a son propre jeu de fonctions, plus restreint ;
* **les échecs reviennent sous forme de `NULL`** ou d'exception à l'exécution : une fonction qui reçoit le mauvais
  sous-type, une géométrie vide et une valeur absente deviennent impossibles à distinguer.

L'ADM répond à chacun de ces points, comme l'ont montré les sections précédentes :

| Frankentype spatial | ADM | Livre de SuperDB |
|---|---|---|
| un type de données `geometry` opaque | une géométrie est un enregistrement ordinaire, d'un type que SuperDB infère | [Records](https://superdb.org/super-sql/types/record.html), [Data Model](https://superdb.org/formats/model.html) |
| des couches de genres mêlés, forcées dans un seul type de colonne | des valeurs de plusieurs types, fusionnées pour le stockage sans perte | [Type Fusion](https://superdb.org/super-sql/type-fusion.html), [Shapes in SuperDB](https://superdb.org/adm.html#shapes-in-superdb) |
| `ST_Dump`, `ST_GeometryN`, un langage de chemins à part | les opérateurs ordinaires : point, indice, `unnest` | [unnest](https://superdb.org/super-sql/operators/unnest.html), [Unnest Instead of Lateral Joins](https://superdb.org/adm.html#unnest-instead-of-lateral-joins) |
| `NULL` pour tout genre d'échec | des erreurs de première classe, et `missing` distinct de `null` | [Errors](https://superdb.org/super-sql/types/error.html), [No NULL Surprises](https://superdb.org/adm.html#no-null-surprises) |
| le sous-type sous forme de chaîne, `ST_GeometryType` | des types nommés et des types somme | [Named Types](https://superdb.org/super-sql/types/named.html), [Unions](https://superdb.org/super-sql/types/union.html) |
| un index spatial, une méthode d'accès spéciale | des tables ordinaires de clés, jointes sur l'égalité | [join](https://superdb.org/super-sql/operators/join.html), [Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition) |

## Pour aller plus loin dans le livre de SuperDB {#further-reading-in-the-superdb-book}

* [The Algebraic Data Model](https://superdb.org/adm.html), le chapitre entier
* [Data Model](https://superdb.org/formats/model.html) : la définition
  formelle des enregistrements, des tableaux, des unions, des erreurs et des types nommés
* [Types](https://superdb.org/super-sql/types/intro.html) en SuperSQL
* [Type Fusion](https://superdb.org/super-sql/type-fusion.html)
* [Declarations](https://superdb.org/super-sql/declarations/intro.html) :
  [fonctions](https://superdb.org/super-sql/declarations/functions.html) et
  [opérateurs](https://superdb.org/super-sql/declarations/operators.html),
  dont l'extension est entièrement constituée
* [Operators](https://superdb.org/super-sql/operators/intro.html) et
  [Functions](https://superdb.org/super-sql/functions/intro.html) de SuperSQL
