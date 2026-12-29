# Collections and Extent

*Functions*

polygons from lines, collections, extent

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

`spatial.collect_geom_array` and `spatial.extent` take an array: SuperSQL has no user-defined aggregate.  Use them after
`aggregate … collect(g)`, or in SQL on `array_agg(g)`; for the extent of a large layer, SuperSQL's own `min` and
`max` over [spatial.bbox](geo_geometry.md#geo_bbox) cost less.

| Function | Returns |
|---|---|
| [`spatial.polygon`](#spatialpolygon) | Polygon |
| [`spatial.collect_geom`](#spatialcollect_geom) | geometry |
| [`spatial.collect_geom_array`](#spatialcollect_geom_array) | geometry |
| [`spatial.extent`](#spatialextent) | record |
| [`spatial.numpoints`](#spatialnumpoints) | int64 |

## spatial.polygon

```
spatial.polygon(line LineString, srid int64) -> Polygon
```

PostGIS: `ST_Polygon(aLineString, srid)`.

A closed line of four positions or more becomes the outer ring of a polygon.  The SRID is accepted and ignored, as in `spatial.setsrid`.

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

## spatial.collect_geom

```
spatial.collect_geom(a geometry, b geometry) -> geometry
```

PostGIS: `ST_Collect(g1, g2)`.

Two single geometries of the same type make the Multi type; anything else makes a `GeometryCollection`, `{type:"GeometryCollection", geometries:[a, b]}`, the inputs kept as they are; a null argument gives the other one, or its error if it is not a valid geometry.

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

## spatial.collect_geom_array

```
spatial.collect_geom_array(gs [geometry]) -> geometry
```

PostGIS: `ST_Collect(geometry[])`, and the aggregate `ST_Collect(geom)`.

The same rule over an array; nulls are skipped, null for no geometry.

As an aggregate, by group:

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

Group `b`, with a single point, still gives a `MultiPoint`: the Multi type comes from all the geometries having the
same single type, however many there are.  A `Point` and a `MultiPoint` make a `GeometryCollection`, not one
`MultiPoint`; and the positions are only gathered, so overlapping polygons stay overlapping (nothing is dissolved).

## spatial.extent

```
spatial.extent(gs [geometry]) -> {xmin, ymin, xmax, ymax: float64}
```

PostGIS: the aggregate `ST_Extent(geom)` (a `box2d`).

The bounding box of all the positions of an array of geometries, in degrees; nulls skipped.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.extent([spatial.point(-71.2, 46.8), {type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, null])"
```
```mdtest-output
{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.85}
```

In SQL, on `array_agg`:

```mdtest-command dir=lib
super -s -c "import spatial SELECT spatial.extent(array_agg(g)) AS box FROM (VALUES (spatial.point(-71.2, 46.8)), (spatial.point(-71.3, 46.9))) AS t(g)"
```
```mdtest-output
{box:{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}}
```

## spatial.numpoints

```
spatial.numpoints(g geometry) -> int64
```

PostGIS: `ST_NumPoints(geom)`.

The positions of a `LineString`; null for any other type (`spatial.npoints` counts the positions of any geometry).

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.numpoints({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), spatial.numpoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[3,null]
```
