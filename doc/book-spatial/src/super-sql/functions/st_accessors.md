# st_* accessors

*Functions*

read the parts and properties of a geometry

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`spatial.area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

These functions read a geometry without changing it.  Indexes start at 1, as in PostGIS.

| Function | Returns |
|---|---|
| [`spatial.x`](#spatialx) | float64 |
| [`spatial.y`](#spatialy) | float64 |
| [`spatial.geometrytype`](#spatialgeometrytype) | string |
| [`spatial.dimension`](#spatialdimension) | int64 |
| [`spatial.isempty`](#spatialisempty) | bool |
| [`spatial.npoints`](#spatialnpoints) | int64 |
| [`spatial.numgeometries`](#spatialnumgeometries) | int64 |
| [`spatial.geometryn`](#spatialgeometryn) | geometry |
| [`spatial.exteriorring`](#spatialexteriorring) | LineString |
| [`spatial.numinteriorrings`](#spatialnuminteriorrings) | int64 |
| [`spatial.interiorringn`](#spatialinteriorringn) | LineString |
| [`spatial.pointn`](#spatialpointn) | Point |
| [`spatial.startpoint`](#spatialstartpoint) | Point |
| [`spatial.endpoint`](#spatialendpoint) | Point |
| [`spatial.isclosed`](#spatialisclosed) | bool |

The common uses below read a small file of shapes, drawn roughly: a lake with an island (a hole), a municipality of
two islands, a river and a weather station.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

## spatial.x

```
spatial.x(p Point) -> float64
```

PostGIS: `ST_X(point)`.

The longitude of a point; an error for any other geometry or an empty point.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.x(spatial.point(-71.2, 46.8))"
```
```mdtest-output
-71.2
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**Longitude of a station**, for a table or a CSV export:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Point' | values {name, lon:spatial.x(g)}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",lon:-71.38}
```

## spatial.y

```
spatial.y(p Point) -> float64
```

PostGIS: `ST_Y(point)`.

The latitude of a point; an error for any other geometry or an empty point.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.y(spatial.point(-71.2, 46.8))"
```
```mdtest-output
46.8
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**Stations north of the 47th parallel**, a filter on the latitude:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Point' | values {name, north:spatial.y(g) > 47.0}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",north:false}
```

## spatial.geometrytype

```
spatial.geometrytype(g geometry) -> string
```

PostGIS: `ST_GeometryType(geom)`.

The type, prefixed with `ST_`.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geometrytype({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
"ST_Polygon"
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**What kind of shape is each row?**  Useful before choosing a function (a predicate takes a point and a polygon):

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | values {name, kind:spatial.geometrytype(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",kind:"ST_Polygon"}
{name:"Saint-François-de-l'Île-d'Orléans",kind:"ST_MultiPolygon"}
{name:"Rivière Saint-Charles",kind:"ST_LineString"}
{name:"Québec/Jean-Lesage station",kind:"ST_Point"}
```

## spatial.dimension

```
spatial.dimension(g geometry) -> int64
```

PostGIS: `ST_Dimension(geom)`.

0 for points, 1 for lines, 2 for polygons.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.dimension(spatial.point(0, 0)), spatial.dimension({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), spatial.dimension({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[0,1,2]
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**Separate areas, lines and points** of a mixed layer: 2, 1, 0.

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | values {name, dim:spatial.dimension(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",dim:2}
{name:"Saint-François-de-l'Île-d'Orléans",dim:2}
{name:"Rivière Saint-Charles",dim:1}
{name:"Québec/Jean-Lesage station",dim:0}
```

## spatial.isempty

```
spatial.isempty(g geometry) -> bool
```

PostGIS: `ST_IsEmpty(geom)`.

True when the geometry has no position; for a GeometryCollection, when none of its members has one.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.isempty({type:'MultiPoint',coordinates:[]}), spatial.isempty(spatial.point(0, 0))]"
```
```mdtest-output
[true,false]
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

**Find rows without a shape** before a computation (a geometry with no coordinates):

```mdtest-command dir=lib
super -s -c "import spatial values {name:'missing', g:{type:'Polygon', coordinates:[]}}, {name:'station', g:{type:'Point', coordinates:[-71.38, 46.79]}} | values {name, empty:spatial.isempty(g)}"
```
```mdtest-output
{name:"missing",empty:true}
{name:"station",empty:false}
```

## spatial.npoints

```
spatial.npoints(g geometry) -> int64
```

PostGIS: `ST_NPoints(geom)`.

The number of positions, the closing position of each ring included; for a GeometryCollection, of all its members.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.npoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
10
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**How detailed is each shape?**  The number of positions, for instance to compare a layer at 1:20 000 with a simplified one:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | values {name, positions:spatial.npoints(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",positions:10}
{name:"Saint-François-de-l'Île-d'Orléans",positions:10}
{name:"Rivière Saint-Charles",positions:5}
{name:"Québec/Jean-Lesage station",positions:1}
```

## spatial.numgeometries

```
spatial.numgeometries(g geometry) -> int64
```

PostGIS: `ST_NumGeometries(geom)`.

The number of parts of a Multi geometry, or of members of a GeometryCollection; 1 for a single geometry.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.numgeometries({type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]],[[[-71.1,46.8],[-71.0,46.8],[-71.0,46.9],[-71.1,46.8]]]]})"
```
```mdtest-output
2
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**How many parts does a municipality have?**  Islands count as parts:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'MultiPolygon' | values {name, parts:spatial.numgeometries(g)}"
```
```mdtest-output
{name:"Saint-François-de-l'Île-d'Orléans",parts:2}
```

## spatial.geometryn

```
spatial.geometryn(g geometry, n int) -> geometry
```

PostGIS: `ST_GeometryN(geom, n)`.

Part `n` of a Multi geometry, or member `n` of a GeometryCollection; a single geometry is its own part 1.  Out of range gives null; an `n` that is
not an integer (`1.0`) gives an error.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geometryn({type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]],[[[-71.1,46.8],[-71.0,46.8],[-71.0,46.9],[-71.1,46.8]]]]}, 2)"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.1,46.8],[-71.,46.8],[-71.,46.9],[-71.1,46.8]]]}
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**The main island alone**, the first part (numbered from 1), and its area:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'MultiPolygon' | values {name, km2:round(spatial.area(spatial.geometryn(g, 1)) / 1e4) / 100}"
```
```mdtest-output
{name:"Saint-François-de-l'Île-d'Orléans",km2:16.91}
```

## spatial.exteriorring

```
spatial.exteriorring(g Polygon) -> LineString
```

PostGIS: `ST_ExteriorRing(polygon)`.

The outer ring of a polygon, as a line; null for other types.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.exteriorring({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]}
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**The shoreline of a lake without its islands**, as a line, and its length:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Polygon' | values {name, km:round(spatial.length(spatial.exteriorring(g)) / 10) / 100}"
```
```mdtest-output
{name:"Lac Saint-Charles",km:11.34}
```

## spatial.numinteriorrings

```
spatial.numinteriorrings(g Polygon) -> int64
```

PostGIS: `ST_NumInteriorRings(polygon)`.

The number of holes of a polygon; null for other types.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.numinteriorrings({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
1
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**Lakes with islands**: the number of holes of each polygon:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Polygon' | values {name, islands:spatial.numinteriorrings(g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",islands:1}
```

## spatial.interiorringn

```
spatial.interiorringn(g Polygon, n int) -> LineString
```

PostGIS: `ST_InteriorRingN(polygon, n)`.

Hole `n` of a polygon, as a line; null when there is no such hole.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.interiorringn({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}, 1)"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]}
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**The shore of the island** (the first hole) and its length in metres:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Polygon' | values {name, island_shore_m:round(spatial.length(spatial.interiorringn(g, 1)))}"
```
```mdtest-output
{name:"Lac Saint-Charles",island_shore_m:1873.}
```

## spatial.pointn

```
spatial.pointn(g LineString, n int) -> Point
```

PostGIS: `ST_PointN(linestring, n)`.

Position `n` of a line; a negative `n` counts from the end (-1 is the last position).  Null when out of range or not a line.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.pointn({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2), spatial.pointn({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, -1)]"
```
```mdtest-output
[{type:"Point",coordinates:[-71.25,46.85]},{type:"Point",coordinates:[-71.2,46.8]}]
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**The third position of the river**, for instance a known landmark on it:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'LineString' | values spatial.astext(spatial.pointn(g, 3))"
```
```mdtest-output
"POINT(-71.29 46.83)"
```

## spatial.startpoint

```
spatial.startpoint(g LineString) -> Point
```

PostGIS: `ST_StartPoint(geom)`.

The first position of a line.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.startpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Point",coordinates:[-71.3,46.8]}
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**Where does the river start** (its first position, upstream as drawn)?

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'LineString' | values spatial.astext(spatial.startpoint(g))"
```
```mdtest-output
"POINT(-71.37 46.86)"
```

## spatial.endpoint

```
spatial.endpoint(g LineString) -> Point
```

PostGIS: `ST_EndPoint(geom)`.

The last position of a line.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.endpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Point",coordinates:[-71.2,46.8]}
```

### Common uses

*Speed at scale: [Constructors and accessors](../../benchmarks.md#constructors-and-accessors) in Benchmarks.*

**Where does it end?**  The mouth, for a line drawn from upstream:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'LineString' | values spatial.astext(spatial.endpoint(g))"
```
```mdtest-output
"POINT(-71.22 46.82)"
```

## spatial.isclosed

```
spatial.isclosed(g geometry) -> bool
```

PostGIS: `ST_IsClosed(geom)`.

True when every line or ring ends where it starts; true for points; for a GeometryCollection, when all its members are closed.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values [spatial.isclosed({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), spatial.isclosed({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[false,true]
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

**Is a line a loop?**  A shoreline traced as a line is closed, a river is not:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Polygon' or g.type == 'LineString' | values {name, closed:spatial.isclosed(g.type == 'Polygon' ? spatial.exteriorring(g) : g)}"
```
```mdtest-output
{name:"Lac Saint-Charles",closed:true}
{name:"Rivière Saint-Charles",closed:false}
```

## The Kinds of Geometry, Typed

*The figure of the four kinds is in [Geometries as ADM Values](../../geospatial/adm-values.md).*

**A geometry is a value whose type says its kind.**  Every position is `[longitude, latitude]`, x first; a
LineString is an array of positions, a Polygon an array of rings (the shell, then the holes), a MultiPolygon an
array of polygons.  The accessors read those parts the same way in both forms, GeoJSON or typed.  Three
geometries of the extracts of `data/`:

```mdtest-command dir=lib
super -s -c "import spatial
  fork
    ( from '../../../../data/grhq/saint-charles.jsonl' | sort -r spatial.length(geometry) | head 1 | values geometry )
    ( from '../../../../data/sda/richelieu.jsonl' | where name == 'Saint-Aimé' | values geometry )
    ( from '../../../../data/montreal/admin.jsonl' | where name == 'Côte-Saint-Luc' | values spatial.transform(geometry, 32198, 4326) )
  | values {g:this, p:spatial.kindof(this) == 'LineString' ? spatial.startpoint(this) : spatial.startpoint(spatial.exteriorring(spatial.geometryn(this, 1)))}
  | values {type:spatial.geometrytype(g), parts:spatial.numgeometries(g), positions:spatial.npoints(g),
            holes:spatial.kindof(g) == 'Polygon' ? spatial.numinteriorrings(g) : null,
            x_lon:round(spatial.x(p) * 1e4) / 1e4, y_lat:round(spatial.y(p) * 1e4) / 1e4}
  | sort type"
```
```mdtest-output
{type:"ST_LineString",parts:1,positions:45,holes:null,x_lon:-71.248,y_lat:46.8149}
{type:"ST_MultiPolygon",parts:3,positions:249,holes:null,x_lon:-73.6827,y_lat:45.4633}
{type:"ST_Polygon",parts:1,positions:57,holes:1,x_lon:-72.9195,y_lat:45.9244}
```

The Point is the school nearest to the first position of the river (the extract has no name, by design).  The
figure is drawn by [`scripts/maps/types-figure.sh`](../../scripts/maps/types-figure.sh) (`sh
doc/book-spatial/src/scripts/maps/types-figure.sh data map.svg` at the root of the repository).  For the typed
form and its accessors `spatial.kindof`, `spatial.coords` and `spatial.parts`, see [Typed and GeoJSON Forms](geo_types.md); for
a first reading, [Geometries as ADM Values](../../geospatial/adm-values.md).

## In SQL

The same functions in a SQL query, on this file:

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT id, spatial.geometrytype(g) AS type, spatial.npoints(g) AS n, spatial.dimension(g) AS dim FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,type:"ST_Polygon",n:5,dim:2}
{id:2,type:"ST_LineString",n:3,dim:1}
{id:3,type:"ST_Point",n:1,dim:0}
```

`n` counts the closing position of the ring, so the four-cornered square gives 5.  The dimension follows the type, not
the content: an empty polygon gives `n` 0 and `dim` 2.

## See also

- [constructors](st_constructors.md), [bounding box](st_bbox.md)
- PostGIS [Geometry Accessors](https://postgis.net/docs/reference.html#Geometry_Accessors)
