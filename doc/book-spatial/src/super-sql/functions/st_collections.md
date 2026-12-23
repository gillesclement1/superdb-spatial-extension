# Collections and Extent

*Functions*

polygons from lines, collections, extent

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

`st_collect_array` and `st_extent` take an array: SuperSQL has no user-defined aggregate.  Use them after
`aggregate … collect(g)`, or in SQL on `array_agg(g)`; for the extent of a large layer, SuperSQL's own `min` and
`max` over [geo_bbox](geo_geometry.md#geo_bbox) cost less.

| Function | Returns |
|---|---|
| [`st_polygon`](#st_polygon) | Polygon |
| [`st_collect`](#st_collect) | geometry |
| [`st_collect_array`](#st_collect_array) | geometry |
| [`st_extent`](#st_extent) | record |
| [`st_numpoints`](#st_numpoints) | int64 |

## st_polygon

```
st_polygon(line LineString, srid int64) -> Polygon
```

PostGIS: `ST_Polygon(aLineString, srid)`.

A closed line of four positions or more becomes the outer ring of a polygon.  The SRID is accepted and ignored, as in `st_setsrid`.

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

## st_collect

```
st_collect(a geometry, b geometry) -> geometry
```

PostGIS: `ST_Collect(g1, g2)`.

Two single geometries of the same type make the Multi type; anything else makes a `GeometryCollection`, `{type:"GeometryCollection", geometries:[a, b]}`, the inputs kept as they are; a null argument gives the other one, or its error if it is not a valid geometry.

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

## st_collect_array

```
st_collect_array(gs [geometry]) -> geometry
```

PostGIS: `ST_Collect(geometry[])`, and the aggregate `ST_Collect(geom)`.

The same rule over an array; nulls are skipped, null for no geometry.

As an aggregate, by group:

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

Group `b`, with a single point, still gives a `MultiPoint`: the Multi type comes from all the geometries having the
same single type, however many there are.  A `Point` and a `MultiPoint` make a `GeometryCollection`, not one
`MultiPoint`; and the positions are only gathered, so overlapping polygons stay overlapping (nothing is dissolved).

## st_extent

```
st_extent(gs [geometry]) -> {xmin, ymin, xmax, ymax: float64}
```

PostGIS: the aggregate `ST_Extent(geom)` (a `box2d`).

The bounding box of all the positions of an array of geometries, in degrees; nulls skipped.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_extent([st_point(-71.2, 46.8), {type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, null])"
```
```mdtest-output
{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.85}
```

In SQL, on `array_agg`:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "SELECT st_extent(array_agg(g)) AS box FROM (VALUES (st_point(-71.2, 46.8)), (st_point(-71.3, 46.9))) AS t(g)"
```
```mdtest-output
{box:{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}}
```

## st_numpoints

```
st_numpoints(g geometry) -> int64
```

PostGIS: `ST_NumPoints(geom)`.

The positions of a `LineString`; null for any other type (`st_npoints` counts the positions of any geometry).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values [st_numpoints({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), st_numpoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[3,null]
```
