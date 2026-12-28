# Collections et emprise {#collections-and-extent}

*Fonctions*

Des polygones à partir de lignes, des collections, l'emprise

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le dossier `lib/`.

`st_collect_array` et `st_extent` prennent un tableau en argument, car SuperSQL ne permet pas encore de définir de
nouvelles fonctions d'agrégation. Employez-les après `aggregate … collect(g)`, ou en SQL sur `array_agg(g)`. Pour
l'emprise d'une grande couche, il est moins coûteux d'appliquer les `min` et `max` de SuperSQL à
[geo_bbox](geo_geometry.md#geo_bbox).

| Fonction | Renvoie |
|---|---|
| [`st_polygon`](#st_polygon) | Polygon |
| [`st_collect`](#st_collect) | geometry |
| [`st_collect_array`](#st_collect_array) | geometry |
| [`st_extent`](#st_extent) | record |
| [`st_numpoints`](#st_numpoints) | int64 |

## st_polygon {#st_polygon}

```
st_polygon(line LineString, srid int64) -> Polygon
```

PostGIS : `ST_Polygon(aLineString, srid)`.

Construit un polygone dont l'anneau extérieur est une ligne fermée de quatre positions ou plus. Le SRID est accepté puis
ignoré, comme dans `st_setsrid`.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_polygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]}, 4326)"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_polygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 4326)"
```
```mdtest-output
error({message:"st_polygon: the line must be closed and have 4 positions or more",on:{type:"LineString",coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}})
```

## st_collect {#st_collect}

```
st_collect(a geometry, b geometry) -> geometry
```

PostGIS : `ST_Collect(g1, g2)`.

Deux géométries simples du même type donnent le type Multi correspondant. Toute autre combinaison donne une
`GeometryCollection`, `{type:"GeometryCollection", geometries:[a, b]}`, qui conserve les entrées telles quelles. Si un
argument est null, la fonction renvoie l'autre argument, ou son erreur s'il n'est pas une géométrie valide.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_collect(st_point(-71.2, 46.8), st_point(-71.3, 46.9)), st_collect(st_point(-71.2, 46.8), {type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::MultiPoint
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
type MultiLineString={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
type Geometry=GeometryCollection|LineString|MultiLineString|MultiPoint|MultiPolygon|Point|Polygon
type GeometryCollection={geometries:[Geometry],bbox?:BBox,foreign?:super(all)}
{geometries:[{coordinates:[-71.2,46.8]}::Point,{coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}::LineString]::[Geometry]}::GeometryCollection
```

## st_collect_array {#st_collect_array}

```
st_collect_array(gs [geometry]) -> geometry
```

PostGIS : `ST_Collect(geometry[])`, et l'agrégat `ST_Collect(geom)`.

Applique la même règle à un tableau. Les null sont ignorés ; le résultat est null s'il n'y a aucune géométrie.

Pour l'employer comme agrégat, par groupe :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {k:'a', g:st_point(1, 2)}, {k:'a', g:st_point(3, 4)}, {k:'b', g:st_point(5, 6)} | aggregate gs:=collect(g) by k | sort k | values {k, g:st_collect_array(gs)}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{k:"a",g:{coordinates:[[1.,2.],[3.,4.]]}::MultiPoint}
{k:"b",g:{coordinates:[[5.,6.]]}::MultiPoint}
```

Le groupe `b`, qui ne compte qu'un point, donne tout de même un `MultiPoint` : le type Multi résulte de ce que toutes
les géométries partagent le même type simple, quel que soit leur nombre. Un `Point` et un `MultiPoint` donnent une
`GeometryCollection`, et non un seul `MultiPoint`. Enfin, la fonction se limite à rassembler les géométries : des
polygones qui se chevauchent continuent de se chevaucher, car aucune fusion n'est effectuée.

## st_extent {#st_extent}

```
st_extent(gs [geometry]) -> {xmin, ymin, xmax, ymax: float64}
```

PostGIS : l'agrégat `ST_Extent(geom)` (une `box2d`).

Le rectangle englobant de toutes les positions d'un tableau de géométries, en degrés ; les null sont ignorés.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_extent([st_point(-71.2, 46.8), {type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, null])"
```
```mdtest-output
{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.85}
```

En SQL, sur `array_agg` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "SELECT st_extent(array_agg(g)) AS box FROM (VALUES (st_point(-71.2, 46.8)), (st_point(-71.3, 46.9))) AS t(g)"
```
```mdtest-output
{box:{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}}
```

## st_numpoints {#st_numpoints}

```
st_numpoints(g geometry) -> int64
```

PostGIS : `ST_NumPoints(geom)`.

Le nombre de positions d'une `LineString` ; null pour tout autre type (`st_npoints`, lui, compte les positions de
n'importe quelle géométrie).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values [st_numpoints({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), st_numpoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[3,null]
```
