# Les données spatiales dans le modèle de données algébrique {#spatial-data-in-the-algebraic-data-model}

SuperDB repose sur le [modèle de données algébrique](https://superdb.org/adm.html)
(ADM) : un seul système de types, dont une ligne relationnelle (un enregistrement, un
type produit) et une valeur JSON (un type somme) sont deux cas particuliers
([Enter Algebraic Data](https://superdb.org/adm.html#enter-algebraic-data)).
Ce chapitre montre ce que l'ADM change pour les données spatiales, selon les trois
principes de l'extension : la géométrie comme donnée, le traitement spatial comme
requête et les index spatiaux comme tables. Il se termine par une comparaison avec la
façon dont la plupart des bases de données spatiales sont construites. Chaque section
renvoie à la partie correspondante du livre de SuperDB ; si l'ADM est nouveau pour
vous, lisez d'abord [son chapitre](https://superdb.org/adm.html).

## La géométrie comme donnée {#geometry-as-data}

Un point dans la ville de Québec, écrit en GeoJSON :
```
{"type":"Point","coordinates":[-71.2,46.8]}
```
L'extension n'ajoute aucun type géométrique au moteur. Une géométrie, telle qu'elle
sort d'un fichier, est une géométrie
[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946), lue comme un
[enregistrement](https://superdb.org/super-sql/types/record.html) SuperDB ordinaire,
et son type est un type d'enregistrement ordinaire que SuperDB infère, affiche et
vérifie comme tout autre ([typeof](https://superdb.org/super-sql/functions/types/typeof.html)
le renvoie sous forme de [valeur de type](https://superdb.org/super-sql/types/type.html)).
(Depuis la 2.0, la bibliothèque déclare aussi un type nommé par genre de géométrie,
en SuperSQL, pour la forme typée : voir [L'étiquette et le type](#the-tag-and-the-type).)
Le point, une ligne, un polygone et leurs formes multiples :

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

La profondeur des tableaux de coordonnées fait partie du type : un point contient
une position, une ligne un tableau de positions, un polygone un tableau d'anneaux, un
multipolygone un tableau de polygones. Les
[tableaux](https://superdb.org/super-sql/types/array.html) s'imbriquent comme la
géométrie qu'ils décrivent, et le langage en voit tout.

### Une couche est une collection de types {#a-layer-is-a-collection-of-types}

Dans l'ADM, une collection n'a pas besoin d'un type unique
([Types, Not Tables](https://superdb.org/adm.html#types-not-tables)). Une couche
qui mêle points, lignes et polygones est simplement une donnée de plusieurs types,
que SuperDB enregistre telle quelle, sans type de colonne commun et sans remplissage :

```mdtest-command
super -s -c "aggregate count() by t:=typeof(coordinates) | sort t" geometries.json
```
```mdtest-output
{t:<[float64]>,count:1}
{t:<[[float64]]>,count:2}
{t:<[[[float64]]]>,count:1}
{t:<[[[[float64]]]]>,count:1}
```

Le compte de 2 regroupe le MultiPoint et le LineString : tous deux sont des tableaux
de positions, donc ils partagent un type (voir [L'étiquette et le type](#the-tag-and-the-type)).
On compte des formes de tableaux, pas des genres de géométrie.

Pour le stockage en colonnes et la vérification des types, SuperDB fusionne ces types
en un seul qui décrit toute la couche, comme le chapitre sur l'ADM le fait avec ses
formes ([Shapes in SuperDB](https://superdb.org/adm.html#shapes-in-superdb),
[Type Fusion](https://superdb.org/super-sql/type-fusion.html),
l'opérateur [fuse](https://superdb.org/super-sql/operators/fuse.html)) :

```mdtest-command
super -s -c "aggregate fuse(this)" geometries.json
```
```mdtest-output
<{type:string,coordinates:[float64|[float64|[float64|[float64]]]]}>
```

Le type fusionné est une [union](https://superdb.org/super-sql/types/union.html)
à chaque niveau d'imbrication. La fusion est inversible : chaque géométrie garde
son propre type et ressort exactement comme elle est entrée. L'inférence de schéma
d'un système relationnel n'a pas d'inverse de ce genre.

### Les parties s'atteignent avec les opérateurs ordinaires {#parts-are-reached-with-ordinary-operators}

On atteint les parties d'une géométrie avec les opérateurs ordinaires de SuperSQL :
les expressions [point](https://superdb.org/super-sql/expressions/dot.html),
[indice](https://superdb.org/super-sql/expressions/index.html) et
[tranche](https://superdb.org/super-sql/expressions/slices.html),
et [unnest](https://superdb.org/super-sql/operators/unnest.html) là où
PostGIS a `ST_Dump` ou `ST_DumpRings` (en SQL, une jointure latérale :
[Unnest Instead of Lateral Joins](https://superdb.org/adm.html#unnest-instead-of-lateral-joins)).
Un carré percé d'un trou carré, puis le nombre de points de chacun de ses
anneaux, l'anneau extérieur en premier :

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

Chaque anneau répète sa première position pour se fermer : un anneau carré a donc
5 points. L'anneau extérieur sort en premier seulement parce que `unnest` garde
l'ordre du tableau, où GeoJSON le place en tête. Sur un MultiPolygon,
`geometry.coordinates` contient des polygones, pas des anneaux, et il faut un second
`unnest`.

### Les erreurs sont des valeurs {#errors-are-values}

Une fonction qui reçoit une valeur qu'elle ne sait pas traiter renvoie une
[erreur](https://superdb.org/super-sql/types/error.html) de première classe qui
porte la valeur fautive, et non `NULL`. L'erreur voyage avec les données, et une
requête peut la détecter avec
[is_error](https://superdb.org/super-sql/functions/errors/is_error.html) ou
[has_error](https://superdb.org/super-sql/functions/errors/has_error.html)
(voir [Error Functions](https://superdb.org/super-sql/functions/errors/intro.html)) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_npoints({type:'Circle',coordinates:[-71.2,46.8],radius:100})"
```
```mdtest-output
error({message:"geo_typed: unknown geometry type",on:{type:"Circle",coordinates:[-71.2,46.8],radius:100}})
```

L'erreur dit pourquoi, et son champ `on` contient le cercle lui-même. Chaque
fonction lit son argument au moyen de `geo_typed` (voir
[Requêtes sur les géométries typées](super-sql/typed-geometries.md)) : une valeur
qui n'est pas une géométrie valide donne donc l'erreur de `geo_typed`, la même pour
toutes les fonctions. Un null
donne `"st: null geometry"` et, quand une fonction n'a aucune valeur à rendre
(la boîte englobante ou la distance d'une géométrie vide), une géométrie vide donne
`"st: empty geometry"` : un mauvais sous-type, une géométrie vide et une valeur
absente ne se ressemblent pas.

### Des coordonnées exactes {#exact-coordinates}

Les coordonnées sont la longitude et la latitude en degrés (WGS 84), comme l'exige
GeoJSON : il n'y a pas de SRID (`st_transform` convertit vers les systèmes projetés
et à partir d'eux ; voir [Dans quel système est une géométrie?](geospatial/coordinates.md#which-system-is-a-geometry-in)).
Ce sont des [nombres float64](https://superdb.org/super-sql/types/numbers.html)
ordinaires de la base de données. Pour
chaque test de position (de quel côté d'une arête se trouve un point, si deux
arêtes se croisent), l'extension les arrondit à une grille de 1e-7 degré (1,1 cm
du nord au sud, moins d'est en ouest loin de l'équateur : 0,76 cm à 46,8° N)
et calcule avec des entiers `int64`. Les tests sont alors exacts sur les
coordonnées arrondies : un point sur une frontière est sur la frontière, alors que
la virgule flottante binaire peut le placer d'un côté ou de l'autre. L'arrondi
lui-même déplace une position d'au plus un demi-pas : un point à 3 mm à l'intérieur
d'une frontière peut être déclaré sur elle. Les mesures (superficies, longueurs,
distances) se calculent en `float64` sur l'ellipsoïde WGS 84, ou dans le plan pour
les coordonnées projetées (voir [Mesurer sur une Terre courbe](geospatial/measuring.md)).

## Le traitement spatial comme requête {#spatial-processing-as-queries}

Une question spatiale est une requête SuperSQL : elle lit des couches, les joint et
écrit le résultat, avec les opérateurs ordinaires du langage.

Une couche se lit en JSON, CSV, Parquet ou [BSUP](https://superdb.org/formats/bsup.html)
comme toute autre donnée, et s'écrit de la même façon
([Input](https://superdb.org/command/input.html),
[Output](https://superdb.org/command/output.html)) : GeoJSON est le format d'entrée
et de sortie, et [GeoParquet](super-sql/operators/geo_geoarrow.md)
est converti à l'entrée.

### Absent n'est pas null {#missing-is-not-null}

Un point qui ne tombe dans aucune région n'est pas la même chose qu'une région dont
le nom est inconnu. Le `LEFT JOIN` de SQL complète les deux avec `NULL` ; en SuperSQL,
une ligne sans correspondance n'a tout simplement pas de champ `right`, et la requête
dit quoi en faire ([Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition),
[No NULL Surprises](https://superdb.org/adm.html#no-null-surprises),
[None and Missing](https://superdb.org/super-sql/types/none.html),
[ok](https://superdb.org/super-sql/functions/generics/ok.html)). Deux
carrés, West (ouest) et East (est), et trois points, dont un hors des deux :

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

Le point 2 se trouve au nord des deux carrés (latitude 46,95, au-dessus de 46,9) :
sa ligne n'a donc pas de champ `right`, et la requête le nomme « outside ».
`st_contains` exclut la frontière : un point sur le méridien commun -71,2 serait
lui aussi « outside », alors que `st_intersects` l'associerait aux deux carrés,
en deux lignes.

Le résultat de la jointure est un enregistrement avec un champ `left` et un champ
`right`, pas une seule ligne large : le point et la région gardent leurs propres
types, et la géométrie de la région n'a jamais à s'étaler dans les colonnes du point.
(Un prédicat scalaire dans `on` donne une boucle imbriquée, qui convient aux petites
entrées ; pour des couches, voir [Joindre sur un prédicat spatial](joins.md).)

## Les index spatiaux comme tables {#spatial-indexes-as-tables}

Le travail que l'extension tire des géométries est lui aussi fait de valeurs.
Les tables qui jouent le rôle d'un index spatial (arêtes, bandes, boîtes,
voir [geo_prepare](super-sql/operators/geo_prepare.md)) sont des
[tables](https://superdb.org/database/intro.html) ordinaires de la base de données,
faites d'enregistrements à coordonnées entières, que toute requête peut lire, et les
prédicats sont des jointures sur leurs clés ([join](https://superdb.org/super-sql/operators/join.html),
[JOIN in SQL](https://superdb.org/super-sql/sql/join.html)). Il n'y a aucune
méthode d'accès à apprendre, et rien qu'une requête ne puisse voir. L'index grossier
dont un filtre par boîte a besoin se construit de la même façon, avec une boîte
enregistrée dans chaque géométrie, un ordre de tri et les cartes de zones
(*zone maps*) du stockage (voir
[L'indexation spatiale à la manière de l'ADM](spatial-indexing.md)).

## L'étiquette et le type {#the-tag-and-the-type}

La première sortie ci-dessus montre une limite de GeoJSON : un MultiPoint et un
LineString ont le même type d'enregistrement, tout comme un MultiLineString et un
Polygon. Leur structure seule ne permet pas de les distinguer ; c'est pourquoi
GeoJSON porte le genre dans un champ `type`, sous forme de chaîne : la même
convention que le champ `"type"` des formes du chapitre sur l'ADM, et l'une des
conventions qu'une application emploie pour écrire en JSON l'étiquette d'un type somme
([The Algebraic Boomerang](https://superdb.org/adm.html#the-algebraic-boomerang)).
L'extension lit ce champ à l'entrée GeoJSON, comme le font les lecteurs GeoJSON.

L'ADM a une meilleure place pour cette information : le type lui-même. Un
[type nommé](https://superdb.org/super-sql/types/named.html) par genre de
géométrie (déclaré par une [déclaration de type](https://superdb.org/super-sql/declarations/types.html))
fait du genre une partie du type de la valeur : SuperDB le connaît alors sans
lire de chaîne. [cast](https://superdb.org/super-sql/functions/types/cast.html)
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

`-s` affiche la définition d'un type nommé avant sa première valeur. Le cast
vérifie la structure, pas l'étiquette : un MultiPoint converti en `<LineString>` est
accepté lui aussi, puisque les deux types sont identiques ; un nom n'est donc juste
que si le `case` qui l'a choisi l'est.

Une fois le genre dans le type, le champ `type` n'a plus rien à dire.
Chaque variante peut se réduire à ses coordonnées, et une requête aiguille sur le
nom, pas sur une chaîne dans les données :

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

Le polygone a 4 sommets parce que son anneau, un triangle, répète sa première
position pour se fermer. Le `where` écarte le MultiPoint et le MultiPolygon :
chaque genre que contient une couche demande sa propre variante.

Une couche typée ainsi à l'entrée est une somme de variantes nommées,
`Point|LineString|Polygon|…`, la forme pour laquelle l'ADM est conçu : dans les termes
du chapitre sur l'ADM, l'`enum` Rust des géométries, avec une variante par genre
([Unions](https://superdb.org/super-sql/types/union.html),
[aiguillage sur une union](https://superdb.org/super-sql/types/union.html#union-dispatch),
[sum_type](https://superdb.org/super-sql/functions/types/sum_type.html)).
Depuis la version 2.0, l'extension emploie des types nommés, déclarés dans
`geo-types.spq`, sans champ `type` ; elle lit encore l'étiquette `type` de
l'entrée GeoJSON, une seule fois, pour la typer (voir
[Requêtes sur les géométries typées](super-sql/typed-geometries.md) et
[Migrer vers la 2.0](migration-2.0.md)).

## Comparaison : le frankentype spatial {#comparison-the-spatial-frankentype}

Le livre de SuperDB part d'un constat sur le JSON dans les bases de données
relationnelles : SQL a absorbé le JSON en l'intégrant comme type de colonne doté
de son propre système de types, et les deux moitiés ne se sont jamais ajustées
([The Mismatch](https://superdb.org/adm.html#the-mismatch)). SuperDB appelle
cette juxtaposition un
[_frankentype_](https://superdb.org/adm.html#the-frankentype). Les données
spatiales sont le plus ancien frankentype de tous.

Presque toutes les bases de données qui gèrent la géométrie le font de la même
façon : un type de colonne, `geometry` (PostGIS, SQL Server, MySQL et d'autres),
`SDO_GEOMETRY` (Oracle) ou `GEOGRAPHY` (BigQuery, Snowflake), et dedans
un second système de types complet :
* **ses propres sous-types** : Point, LineString, Polygon, leurs formes Multi et
  GeometryCollection, avec ou sans les dimensions Z et M ;
* **ses propres métadonnées** : un SRID qui dit comment lire les coordonnées ;
* **sa propre sérialisation** : WKB et WKT, avec EWKB et EWKT pour le SRID ;
* **ses propres fonctions** : plusieurs centaines de fonctions `ST_*`, souvent en
  double, une fois pour `geometry` et une fois pour `geography` ;
* **son propre index** : une méthode d'accès GiST ou R-tree construite pour ce seul
  type.

Une table de régions s'écrit alors
```sql
CREATE TABLE regions (code TEXT, name TEXT, geom geometry(MultiPolygon, 4326))
```
et, écrite comme un type
([Relational Schema as a Type](https://superdb.org/adm.html#relational-schema-as-a-type)),
une ligne est
```
{code:string,name:string,geom:geometry}
```
La partie extérieure appartient à SQL. Le `geometry` qu'elle contient est opaque pour
SQL, et on retrouve chaque inadéquation du frankentype JSON :
* **le vérificateur de types est aveugle à l'intérieur.** Le modificateur de type
  `geometry(MultiPolygon, 4326)` est une contrainte vérifiée à l'insertion, pas un
  type avec lequel le langage raisonne : le résultat d'une expression est simplement
  `geometry`, et rien ne vérifie qu'une fonction reçoit un polygone plutôt qu'une ligne ;
* **le sous-type est une chaîne.** Pour savoir ce qu'est une valeur, une requête
  appelle `ST_GeometryType(geom)` et compare la réponse à `'ST_Polygon'` ;
  pour atteindre les parties, elle appelle `ST_Dump`, `ST_GeometryN` ou
  `ST_ExteriorRing`, un langage de chemins à part ;
* **deux mondes exigent des ponts.** Passer des mesures planaires aux mesures
  géodésiques oblige à convertir vers un autre frankentype, `geom::geography`, avec
  son propre jeu de fonctions, plus petit ;
* **les échecs reviennent en `NULL`** ou en exception à l'exécution : une
  fonction qui reçoit le mauvais sous-type, une géométrie vide et une valeur absente
  se ressemblent.

Chacun de ces points a une réponse dans l'ADM, donnée dans les sections ci-dessus :

| Frankentype spatial | ADM | Livre de SuperDB |
|---|---|---|
| un type de colonne `geometry` opaque | une géométrie est un enregistrement ordinaire, d'un type que SuperDB infère | [Records](https://superdb.org/super-sql/types/record.html), [Data Model](https://superdb.org/formats/model.html) |
| des couches de genres mêlés forcées dans un seul type de colonne | des valeurs de plusieurs types, fusionnées pour le stockage sans perte | [Type Fusion](https://superdb.org/super-sql/type-fusion.html), [Shapes in SuperDB](https://superdb.org/adm.html#shapes-in-superdb) |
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
  dont l'extension est entièrement faite
* [Operators](https://superdb.org/super-sql/operators/intro.html) et
  [Functions](https://superdb.org/super-sql/functions/intro.html) de SuperSQL
