# Accesseurs st_* {#st_-accessors}

*Fonctions*

Lire les parties et les propriétés d'une géométrie

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre).  Les exemples s'exécutent dans le
dossier `lib/`.  Les géométries sont des valeurs GeoJSON ou typées, l'une ou l'autre forme comme argument
(voir [Types](../types.md) et [Requêtes sur les géométries typées](../typed-geometries.md)) ; les noms s'écrivent en
minuscules seulement (`st_area`, pas `ST_Area`) : les fonctions utilisateur de SuperSQL sont sensibles à la casse.

Ces fonctions lisent une géométrie sans la modifier.  Les indices commencent à 1, comme dans PostGIS.

| Fonction | Renvoie |
|---|---|
| [`st_x`](#st_x) | float64 |
| [`st_y`](#st_y) | float64 |
| [`st_geometrytype`](#st_geometrytype) | string |
| [`st_dimension`](#st_dimension) | int64 |
| [`st_isempty`](#st_isempty) | bool |
| [`st_npoints`](#st_npoints) | int64 |
| [`st_numgeometries`](#st_numgeometries) | int64 |
| [`st_geometryn`](#st_geometryn) | geometry |
| [`st_exteriorring`](#st_exteriorring) | LineString |
| [`st_numinteriorrings`](#st_numinteriorrings) | int64 |
| [`st_interiorringn`](#st_interiorringn) | LineString |
| [`st_pointn`](#st_pointn) | Point |
| [`st_startpoint`](#st_startpoint) | Point |
| [`st_endpoint`](#st_endpoint) | Point |
| [`st_isclosed`](#st_isclosed) | bool |

Les usages courants ci-dessous lisent un petit fichier de formes, tracées grossièrement : un lac avec une île (un trou), une municipalité de
deux îles, une rivière et une station météorologique.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

## st_x {#st_x}

```
st_x(p Point) -> float64
```

PostGIS : `ST_X(point)`.

La longitude d'un point ; une erreur pour toute autre géométrie ou pour un point vide.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_x(st_point(-71.2, 46.8))"
```
```mdtest-output
-71.2
```

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**La longitude d'une station**, pour un tableau ou un export CSV :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values {name, lon:st_x(g)}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",lon:-71.38}
```

## st_y {#st_y}

```
st_y(p Point) -> float64
```

PostGIS : `ST_Y(point)`.

La latitude d'un point ; une erreur pour toute autre géométrie ou pour un point vide.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_y(st_point(-71.2, 46.8))"
```
```mdtest-output
46.8
```

### Usages courants {#common-uses-1}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Les stations au nord du 47e parallèle**, un filtre sur la latitude :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values {name, north:st_y(g) > 47.0}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",north:false}
```

## st_geometrytype {#st_geometrytype}

```
st_geometrytype(g geometry) -> string
```

PostGIS : `ST_GeometryType(geom)`.

Le type, précédé de `ST_`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_geometrytype({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
"ST_Polygon"
```

### Usages courants {#common-uses-2}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**Quel genre de forme porte chaque ligne?**  Utile avant de choisir une fonction (un prédicat prend un point et un polygone) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | values {name, kind:st_geometrytype(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",kind:"ST_Polygon"}
{name:"Saint-François-de-l'Île-d'Orléans",kind:"ST_MultiPolygon"}
{name:"Rivière Saint-Charles",kind:"ST_LineString"}
{name:"Québec/Jean-Lesage station",kind:"ST_Point"}
```

## st_dimension {#st_dimension}

```
st_dimension(g geometry) -> int64
```

PostGIS : `ST_Dimension(geom)`.

0 pour les points, 1 pour les lignes, 2 pour les polygones.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_dimension(st_point(0, 0)), st_dimension({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), st_dimension({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[0,1,2]
```

### Usages courants {#common-uses-3}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**Séparer les surfaces, les lignes et les points** d'une couche mixte : 2, 1, 0.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | values {name, dim:st_dimension(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",dim:2}
{name:"Saint-François-de-l'Île-d'Orléans",dim:2}
{name:"Rivière Saint-Charles",dim:1}
{name:"Québec/Jean-Lesage station",dim:0}
```

## st_isempty {#st_isempty}

```
st_isempty(g geometry) -> bool
```

PostGIS : `ST_IsEmpty(geom)`.

Vrai quand la géométrie n'a aucune position ; pour une GeometryCollection, quand aucun de ses membres n'en a.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_isempty({type:'MultiPoint',coordinates:[]}), st_isempty(st_point(0, 0))]"
```
```mdtest-output
[true,false]
```

### Usages courants {#common-uses-4}

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Trouver les lignes sans forme** avant un calcul (une géométrie sans coordonnées) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {name:'missing', g:{type:'Polygon', coordinates:[]}}, {name:'station', g:{type:'Point', coordinates:[-71.38, 46.79]}} | values {name, empty:st_isempty(g)}"
```
```mdtest-output
{name:"missing",empty:true}
{name:"station",empty:false}
```

## st_npoints {#st_npoints}

```
st_npoints(g geometry) -> int64
```

PostGIS : `ST_NPoints(geom)`.

Le nombre de positions, y compris la position de fermeture de chaque anneau ; pour une GeometryCollection, celui de tous ses membres.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_npoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
10
```

### Usages courants {#common-uses-5}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**À quel point chaque forme est-elle détaillée?**  Le nombre de positions, par exemple pour comparer une couche au 1:20 000 avec une couche simplifiée :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | values {name, positions:st_npoints(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",positions:10}
{name:"Saint-François-de-l'Île-d'Orléans",positions:10}
{name:"Rivière Saint-Charles",positions:5}
{name:"Québec/Jean-Lesage station",positions:1}
```

## st_numgeometries {#st_numgeometries}

```
st_numgeometries(g geometry) -> int64
```

PostGIS : `ST_NumGeometries(geom)`.

Le nombre de parties d'une géométrie Multi, ou de membres d'une GeometryCollection ; 1 pour une géométrie simple.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_numgeometries({type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]],[[[-71.1,46.8],[-71.0,46.8],[-71.0,46.9],[-71.1,46.8]]]]})"
```
```mdtest-output
2
```

### Usages courants {#common-uses-6}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Combien de parties une municipalité a-t-elle?**  Les îles comptent comme des parties :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'MultiPolygon' | values {name, parts:st_numgeometries(g)}"
```
```mdtest-output
{name:"Saint-François-de-l'Île-d'Orléans",parts:2}
```

## st_geometryn {#st_geometryn}

```
st_geometryn(g geometry, n int) -> geometry
```

PostGIS : `ST_GeometryN(geom, n)`.

La partie `n` d'une géométrie Multi, ou le membre `n` d'une GeometryCollection ; une géométrie simple est sa propre partie 1.  Hors limites, le résultat est null ; un `n` qui
n'est pas un entier (`1.0`) donne une erreur.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_geometryn({type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]],[[[-71.1,46.8],[-71.0,46.8],[-71.0,46.9],[-71.1,46.8]]]]}, 2)"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.1,46.8],[-71.,46.8],[-71.,46.9],[-71.1,46.8]]]}
```

### Usages courants {#common-uses-7}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**L'île principale seule**, la première partie (numérotée à partir de 1), et sa superficie :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'MultiPolygon' | values {name, km2:round(st_area(st_geometryn(g, 1)) / 1e4) / 100}"
```
```mdtest-output
{name:"Saint-François-de-l'Île-d'Orléans",km2:16.91}
```

## st_exteriorring {#st_exteriorring}

```
st_exteriorring(g Polygon) -> LineString
```

PostGIS : `ST_ExteriorRing(polygon)`.

L'anneau extérieur d'un polygone, sous forme de ligne ; null pour les autres types.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_exteriorring({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]}
```

### Usages courants {#common-uses-8}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**La rive d'un lac sans ses îles**, sous forme de ligne, et sa longueur :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Polygon' | values {name, km:round(st_length(st_exteriorring(g)) / 10) / 100}"
```
```mdtest-output
{name:"Lac Saint-Charles",km:11.34}
```

## st_numinteriorrings {#st_numinteriorrings}

```
st_numinteriorrings(g Polygon) -> int64
```

PostGIS : `ST_NumInteriorRings(polygon)`.

Le nombre de trous d'un polygone ; null pour les autres types.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_numinteriorrings({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
1
```

### Usages courants {#common-uses-9}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**Les lacs qui ont des îles** : le nombre de trous de chaque polygone :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Polygon' | values {name, islands:st_numinteriorrings(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",islands:1}
```

## st_interiorringn {#st_interiorringn}

```
st_interiorringn(g Polygon, n int) -> LineString
```

PostGIS : `ST_InteriorRingN(polygon, n)`.

Le trou `n` d'un polygone, sous forme de ligne ; null quand ce trou n'existe pas.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_interiorringn({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}, 1)"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]}
```

### Usages courants {#common-uses-10}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**La rive de l'île** (le premier trou) et sa longueur en mètres :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Polygon' | values {name, island_shore_m:round(st_length(st_interiorringn(g, 1)))}"
```
```mdtest-output
{name:"Lac Saint-Charles",island_shore_m:1873.}
```

## st_pointn {#st_pointn}

```
st_pointn(g LineString, n int) -> Point
```

PostGIS : `ST_PointN(linestring, n)`.

La position `n` d'une ligne ; un `n` négatif compte à partir de la fin (-1 est la dernière position).  Null hors limites ou si ce n'est pas une ligne.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_pointn({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2), st_pointn({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, -1)]"
```
```mdtest-output
[{type:"Point",coordinates:[-71.25,46.85]},{type:"Point",coordinates:[-71.2,46.8]}]
```

### Usages courants {#common-uses-11}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**La troisième position de la rivière**, par exemple un repère connu sur son cours :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'LineString' | values st_astext(st_pointn(g, 3))"
```
```mdtest-output
"POINT(-71.29 46.83)"
```

## st_startpoint {#st_startpoint}

```
st_startpoint(g LineString) -> Point
```

PostGIS : `ST_StartPoint(geom)`.

La première position d'une ligne.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_startpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Point",coordinates:[-71.3,46.8]}
```

### Usages courants {#common-uses-12}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**Où la rivière commence-t-elle** (sa première position, en amont tel qu'elle est tracée)?

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'LineString' | values st_astext(st_startpoint(g))"
```
```mdtest-output
"POINT(-71.37 46.86)"
```

## st_endpoint {#st_endpoint}

```
st_endpoint(g LineString) -> Point
```

PostGIS : `ST_EndPoint(geom)`.

La dernière position d'une ligne.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_endpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Point",coordinates:[-71.2,46.8]}
```

### Usages courants {#common-uses-13}

*La vitesse à grande échelle : [Constructeurs et accesseurs](../../benchmarks.md#constructors-and-accessors) dans les Bancs d'essai.*

**Où finit-elle?**  L'embouchure, pour une ligne tracée depuis l'amont :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'LineString' | values st_astext(st_endpoint(g))"
```
```mdtest-output
"POINT(-71.22 46.82)"
```

## st_isclosed {#st_isclosed}

```
st_isclosed(g geometry) -> bool
```

PostGIS : `ST_IsClosed(geom)`.

Vrai quand chaque ligne ou anneau se termine là où il commence ; vrai pour les points ; pour une GeometryCollection, quand tous ses membres sont fermés.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_isclosed({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), st_isclosed({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[false,true]
```

### Usages courants {#common-uses-14}

*La vitesse à grande échelle : [Prédicats](../../benchmarks.md#predicates) dans les Bancs d'essai.*

**Une ligne forme-t-elle une boucle?**  Une rive tracée comme une ligne est fermée, une rivière ne l'est pas :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Polygon' or g.type == 'LineString' | values {name, closed:st_isclosed(g.type == 'Polygon' ? st_exteriorring(g) : g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",closed:true}
{name:"Rivière Saint-Charles",closed:false}
```

## Les genres de géométrie, typés {#the-kinds-of-geometry-typed}

*La figure des quatre genres se trouve dans [Les géométries comme valeurs de l'ADM](../../geospatial/adm-values.md).*

**Une géométrie est une valeur dont le type dit le genre.**  Chaque position est `[longitude, latitude]`, x d'abord ; une
LineString est un tableau de positions, un Polygon un tableau d'anneaux (l'anneau extérieur, puis les trous), un MultiPolygon un
tableau de polygones.  Les accesseurs lisent ces parties de la même façon sous les deux formes, GeoJSON ou typée.  Trois
géométries des extraits de `data/` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  fork
    ( from '../../../../data/grhq/saint-charles.jsonl' | sort -r st_length(geometry) | head 1 | values geometry )
    ( from '../../../../data/sda/richelieu.jsonl' | where name == 'Saint-Aimé' | values geometry )
    ( from '../../../../data/montreal/admin.jsonl' | where name == 'Côte-Saint-Luc' | values st_transform(geometry, 32198, 4326) )
  | values {g:this, p:geo_kind(this) == 'LineString' ? st_startpoint(this) : st_startpoint(st_exteriorring(st_geometryn(this, 1)))}
  | values {type:st_geometrytype(g), parts:st_numgeometries(g), positions:st_npoints(g),
            holes:geo_kind(g) == 'Polygon' ? st_numinteriorrings(g) : null,
            x_lon:round(st_x(p) * 1e4) / 1e4, y_lat:round(st_y(p) * 1e4) / 1e4}
  | sort type"
```
```mdtest-output
{type:"ST_LineString",parts:1,positions:45,holes:null,x_lon:-71.248,y_lat:46.8149}
{type:"ST_MultiPolygon",parts:3,positions:249,holes:null,x_lon:-73.6827,y_lat:45.4633}
{type:"ST_Polygon",parts:1,positions:57,holes:1,x_lon:-72.9195,y_lat:45.9244}
```

Le Point est l'école la plus proche de la première position de la rivière (l'extrait ne contient aucun nom, à dessein).  La
figure est dessinée par [`scripts/maps/types-figure.sh`](../../scripts/maps/types-figure.sh) (`sh
doc/book-spatial/src/scripts/maps/types-figure.sh data map.svg` à la racine du dépôt).  Pour la forme
typée et ses accesseurs `geo_kind`, `geo_coords` et `geo_parts`, voir [Formes typée et GeoJSON](geo_types.md) ; pour
une première lecture, [Les géométries comme valeurs de l'ADM](../../geospatial/adm-values.md).

## En SQL {#in-sql}

Les mêmes fonctions dans une requête SQL, sur ce fichier :

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_geometrytype(g) AS type, st_npoints(g) AS n, st_dimension(g) AS dim FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,type:"ST_Polygon",n:5,dim:2}
{id:2,type:"ST_LineString",n:3,dim:1}
{id:3,type:"ST_Point",n:1,dim:0}
```

`n` compte la position de fermeture de l'anneau, donc le carré à quatre coins donne 5.  La dimension suit le type, pas
le contenu : un polygone vide donne `n` 0 et `dim` 2.

## Voir aussi {#see-also}

- [Constructeurs](st_constructors.md), [Boîte englobante](st_bbox.md)
- PostGIS [Geometry Accessors](https://postgis.net/docs/reference.html#Geometry_Accessors)
