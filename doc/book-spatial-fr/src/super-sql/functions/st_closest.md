# st_* distance sur la sphère, point le plus proche {#st_-sphere-distance-closest-point}

*Fonctions*

Les distances sur la sphère et les points les plus proches

| En un coup d'œil | |
|---|---|
| Entrée | un point et une géométrie quelconque, GeoJSON ou typée |
| Sortie | `st_distancesphere` : float64 ; `st_closestpoint` : un Point ; `st_shortestline` : une LineString |
| Unités | longitude et latitude : mètres, sur une sphère (`st_distancesphere`, 0,2 % de moins que l'ellipsoïde entre Québec et Montréal) ; coordonnées projetées : les unités de la projection, dans le plan |
| Cas limites | deux lignes ou deux polygones : une erreur qui renvoie aux opérateurs |
| Limites | entre un point et une ligne ou un polygone, chaque arête est lue |
| Voir aussi | [st_distance](st_measures.md#st_distance) sur l'ellipsoïde, [geo_point_distance](../operators/geo_measures.md#geo_point_distance) pour des couches entières |

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le dossier `lib/`.

`st_distancesphere` mesure sur la sphère, comme PostGIS ; les autres mesures de la bibliothèque se font sur
l'ellipsoïde WGS 84 (voir [st_distance](st_measures.md#st_distance)). Comme `st_distance`, ces fonctions mettent un
point en relation avec une géométrie quelconque. Deux lignes ou deux polygones produisent une erreur, car le calcul
entre deux géométries quelconques relève des opérateurs de flux.

Performance : pour un point et une ligne ou un polygone, la fonction lit chaque arête de la géométrie. Ce coût est
acceptable pour quelques géométries ou quelques milliers de lignes (voir les mesures dans les
[Bancs d'essai](../../benchmarks.md#measures)). Pour mettre chaque point d'une couche en relation avec chaque polygone
d'une autre, employez les [opérateurs](../operators/geo_measures.md).

| Fonction | Renvoie |
|---|---|
| [`st_distancesphere`](#st_distancesphere) | float64 |
| [`st_closestpoint`](#st_closestpoint) | Point |
| [`st_shortestline`](#st_shortestline) | LineString |

Les usages courants ci-dessous s'appuient sur un tronçon de la rivière Saint-Charles, tracé à main levée sous forme
de ligne, et sur quelques points voisins :

```mdtest-input riviere.json
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
```
```mdtest-input points.json
{"id":1,"kind":"school","lon":-71.30,"lat":46.835}
{"id":2,"kind":"school","lon":-71.28,"lat":46.85}
{"id":3,"kind":"contaminated site","lon":-71.2905,"lat":46.8305}
{"id":4,"kind":"contaminated site","lon":-71.26,"lat":46.835}
```

## st_distancesphere {#st_distancesphere}

```
st_distancesphere(a geometry, b geometry) -> float64
```

PostGIS : `ST_DistanceSphere(geomA, geomB)`.

La distance en mètres sur la sphère de rayon (2a + b) / 3 = 6 371 008,7714 m, le rayon qu'emploie PostGIS pour le
SRID 4326. Les arêtes sont des arcs de grand cercle, et un point situé à l'intérieur d'un polygone est à une distance
de 0.

Performance : pour deux points, le calcul a un coût comparable à celui de `st_distance`. Pour un point et une ligne
ou un polygone, il devient lent sur un grand nombre de lignes (voir ci-dessus et les
[Bancs d'essai](../../benchmarks.md#measures)).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values [st_distancesphere(st_point(-71.2, 46.8), st_point(-71.3, 46.9)), st_distancesphere(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_distancesphere(st_point(-71.25, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[13471.288538459905,5558.543703293481,0.]
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Classer rapidement des points selon leur distance à la rivière**, sur la sphère (l'écart avec l'ellipsoïde, environ
0,3 %, n'affecte pas le classement) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -static -s -c "SELECT p.id, round(st_distancesphere(st_point(p.lon, p.lat), r.g)) AS sphere, round(st_distance(st_point(p.lon, p.lat), r.g)) AS ellipsoid FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/riviere.json' AS r ORDER BY sphere"
```
```mdtest-output
{id:3,sphere:39.,ellipsoid:39.}
{id:1,sphere:261.,ellipsoid:261.}
{id:4,sphere:1305.,ellipsoid:1306.}
{id:2,sphere:2350.,ellipsoid:2350.}
```

## st_closestpoint {#st_closestpoint}

```
st_closestpoint(a geometry, b geometry) -> Point
```

PostGIS : `ST_ClosestPoint(geomA, geomB)`.

Le point de `a` le plus proche de `b`, quand l'un des deux est un point. Les arêtes sont traitées comme des arcs de
grand cercle (comme PostGIS sur `geography`), et un point situé à l'intérieur d'un polygone est son propre point le
plus proche.

Le modèle d'arête varie d'une fonction à l'autre : `st_closestpoint` et [st_linelocatepoint](st_lines.md) suivent
des arcs de grand cercle, [st_distance](st_measures.md) et les prédicats, des segments droits en longitude et
latitude, et les superficies, des géodésiques. Sur une longue arête, ces modèles divergent : le point le plus proche
peut donc se situer légèrement à côté de la frontière sur laquelle reposent les prédicats.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_closestpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, st_point(-71.25, 46.9)), st_closestpoint({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.95))"
```
```mdtest-output
{type:"Point",coordinates:[-71.25,46.85]}
{type:"Point",coordinates:[-71.25,46.900010884325475]}
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Où la rivière passe-t-elle au plus près d'un terrain contaminé ?** Le résultat indique l'endroit où prélever
l'eau en aval du terrain 3 :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "from '$HOME/points.json' | where id == 3 | cross join (from '$HOME/riviere.json') as {p, r} | values st_astext(st_closestpoint(r.g, st_point(p.lon, p.lat)))"
```
```mdtest-output
"POINT(-71.290676758414 46.83016933645202)"
```

## st_shortestline {#st_shortestline}

```
st_shortestline(a geometry, b geometry) -> LineString
```

PostGIS : `ST_ShortestLine(geomA, geomB)`.

La ligne qui va de `st_closestpoint(a, b)` à `st_closestpoint(b, a)`.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_shortestline(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.25,46.95],[-71.25,46.900010884325475]]}::LineString
```

### Usages courants {#common-uses-2}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Tracer sur la carte la ligne qui relie chaque école à la rivière**, avec sa longueur :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "from '$HOME/points.json' | where kind == 'school' | cross join (from '$HOME/riviere.json') as {p, r} | values {id:p.id, line:st_astext(st_shortestline(st_point(p.lon, p.lat), r.g)), m:round(st_length(st_shortestline(st_point(p.lon, p.lat), r.g)))}"
```
```mdtest-output
{id:1,line:"LINESTRING(-71.3 46.835,-71.30117767163998 46.83279619552728)",m:261.}
{id:2,line:"LINESTRING(-71.28 46.85,-71.29061324458192 46.830153444427324)",m:2350.}
```
