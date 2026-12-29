# Collections et emprise {#collections-and-extent}

*Fonctions*

Des polygones à partir de lignes, des collections, l'emprise

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le dossier `lib/`.

`spatial.collect_geom_array` et `spatial.extent` prennent un tableau en argument, car SuperSQL ne permet pas encore de définir de
nouvelles fonctions d'agrégation. Employez-les après `aggregate … collect(g)`, ou en SQL sur `array_agg(g)`. Pour
l'emprise d'une grande couche, il est moins coûteux d'appliquer les `min` et `max` de SuperSQL à
[spatial.bbox](geo_geometry.md#geo_bbox).

| Fonction | Renvoie |
|---|---|
| [`spatial.polygon`](#spatialpolygon) | Polygon |
| [`spatial.collect_geom`](#spatialcollect_geom) | geometry |
| [`spatial.collect_geom_array`](#spatialcollect_geom_array) | geometry |
| [`spatial.extent`](#spatialextent) | record |
| [`spatial.numpoints`](#spatialnumpoints) | int64 |

## spatial.polygon {#spatialpolygon}

```
spatial.polygon(line LineString, srid int64) -> Polygon
```

PostGIS : `ST_Polygon(aLineString, srid)`.

Construit un polygone dont l'anneau extérieur est une ligne fermée de quatre positions ou plus. Le SRID est accepté puis
ignoré, comme dans `spatial.setsrid`.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.polygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]}, 4326)"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}
```

```mdtest-command dir=lib
super -s -c "import spatial values spatial.polygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 4326)"
```
```mdtest-output
error({message:"spatial.polygon: the line must be closed and have 4 positions or more",on:{type:"LineString",coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}})
```

## spatial.collect_geom {#spatialcollect_geom}

```
spatial.collect_geom(a geometry, b geometry) -> geometry
```

PostGIS : `ST_Collect(g1, g2)`.

Deux géométries simples du même type donnent le type Multi correspondant. Toute autre combinaison donne une
`GeometryCollection`, `{type:"GeometryCollection", geometries:[a, b]}`, qui conserve les entrées telles quelles. Si un
argument est null, la fonction renvoie l'autre argument, ou son erreur s'il n'est pas une géométrie valide.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.collect_geom(spatial.point(-71.2, 46.8), spatial.point(-71.3, 46.9)), spatial.collect_geom(spatial.point(-71.2, 46.8), {type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPoint"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::spatial.MultiPoint
type "spatial.LineString"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.MultiLineString"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Polygon"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Geometry"="spatial.GeometryCollection"|"spatial.LineString"|"spatial.MultiLineString"|"spatial.MultiPoint"|"spatial.MultiPolygon"|"spatial.Point"|"spatial.Polygon"
type "spatial.GeometryCollection"={geometries:["spatial.Geometry"],bbox?:"spatial.BBox",foreign?:super(all)}
{geometries:[{coordinates:[-71.2,46.8]}::spatial.Point,{coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}::spatial.LineString]::[Geometry]}::spatial.GeometryCollection
```

## spatial.collect_geom_array {#spatialcollect_geom_array}

```
spatial.collect_geom_array(gs [geometry]) -> geometry
```

PostGIS : `ST_Collect(geometry[])`, et l'agrégat `ST_Collect(geom)`.

Applique la même règle à un tableau. Les null sont ignorés ; le résultat est null s'il n'y a aucune géométrie.

Pour l'employer comme agrégat, par groupe :

```mdtest-command dir=lib
super -s -c "import spatial values {k:'a', g:spatial.point(1, 2)}, {k:'a', g:spatial.point(3, 4)}, {k:'b', g:spatial.point(5, 6)} | aggregate gs:=collect(g) by k | sort k | values {k, g:spatial.collect_geom_array(gs)}"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPoint"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
{k:"a",g:{coordinates:[[1.,2.],[3.,4.]]}::spatial.MultiPoint}
{k:"b",g:{coordinates:[[5.,6.]]}::spatial.MultiPoint}
```

Le groupe `b`, qui ne compte qu'un point, donne tout de même un `MultiPoint` : le type Multi résulte de ce que toutes
les géométries partagent le même type simple, quel que soit leur nombre. Un `Point` et un `MultiPoint` donnent une
`GeometryCollection`, et non un seul `MultiPoint`. Enfin, la fonction se limite à rassembler les géométries : des
polygones qui se chevauchent continuent de se chevaucher, car aucune fusion n'est effectuée.

## spatial.extent {#spatialextent}

```
spatial.extent(gs [geometry]) -> {xmin, ymin, xmax, ymax: float64}
```

PostGIS : l'agrégat `ST_Extent(geom)` (une `box2d`).

Le rectangle englobant de toutes les positions d'un tableau de géométries, en degrés ; les null sont ignorés.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.extent([spatial.point(-71.2, 46.8), {type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, null])"
```
```mdtest-output
{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.85}
```

En SQL, sur `array_agg` :

```mdtest-command dir=lib
super -s -c "import spatial SELECT spatial.extent(array_agg(g)) AS box FROM (VALUES (spatial.point(-71.2, 46.8)), (spatial.point(-71.3, 46.9))) AS t(g)"
```
```mdtest-output
{box:{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}}
```

## spatial.numpoints {#spatialnumpoints}

```
spatial.numpoints(g geometry) -> int64
```

PostGIS : `ST_NumPoints(geom)`.

Le nombre de positions d'une `LineString` ; null pour tout autre type (`spatial.npoints`, lui, compte les positions de
n'importe quelle géométrie).

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.numpoints({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), spatial.numpoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[3,null]
```
