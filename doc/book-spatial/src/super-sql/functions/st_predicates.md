# st_* predicates

*Functions*

point × point and point × polygon relations, for one point at a time

| At a glance | |
|---|---|
| Input | a Point and a Point, or a Point and a Polygon or MultiPolygon, GeoJSON or typed |
| Output | bool |
| Units | none |
| Coordinate assumption | planar: each edge straight between its positions, in longitude and latitude or in the plane of a projection; exact on a grid of 1e-7 degree (about 1 cm), or of 1 cm for projected coordinates |
| Edge cases | a point on the boundary: `st_contains` false, `st_covers` and `st_intersects` true; an empty polygon: null (`st_contains` and `st_covers` of a point by a polygon: false); a null geometry, an empty point: an error |
| Limitations | two polygons, a line or a collection: an error that points to the operators; one call reads every edge of the polygon |
| Related | [Relations](../../geospatial/relations.md) for the ideas, [geo_locate](../operators/geo_locate.md) for whole layers, [geo_relate](../operators/geo_relate.md) and [geo_de9im_staged](../operators/geo_de9im.md) for polygons |

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

Use them to test one point against a polygon or another point: is this address in this municipality?  They take
a Point and a Point, or a Point and a Polygon or MultiPolygon.  An empty Polygon or MultiPolygon gives null against a
point (`st_intersects`, `st_disjoint`, `st_contains` and `st_covers` of the polygon, `st_within` and `st_coveredby` of
the point); `st_contains` and `st_covers` of a point by a polygon are false, empty or not.  Any other pair gives an
error: a line, a MultiPoint, a GeometryCollection or two polygons give `st: only point x point and point x
polygon here…`, an empty Point `st: empty geometry` and a null value `st: null geometry`, as the measures.

The predicates are exact on rounded coordinates: coordinates are rounded to 1e-7 degree (about 1 cm) and the
point-in-polygon test (crossing number over every ring) runs on integers in `int64`.  A point on the boundary is
reported as such.  Two points closer than the grid step are the same point: `st_intersects` of two points 1e-9
degree apart is true.  They
are planar in longitude and latitude, as PostGIS on `geometry`.

The point-in-polygon predicates are planar, so they also take projected coordinates (metres, such as EPSG:32198):
when the polygon has a coordinate beyond 360 in absolute value, its grid is the power of 10 that keeps the
coordinates under 1e9 units (100 per metre, the centimetre, up to 10 000 km), and the test stays exact on that grid.
The measures (`st_distance`, `st_dwithin`, `st_area`, `st_length`, ...) are then planar too (see [st_* measures](st_measures.md)).

They are scalars for one point against one polygon: each call reads every edge of the polygon, unless the polygon
carries its bounding box (the member `bbox`, added once by [st_addbbox](st_bbox.md#st_addbbox)) and the point is
outside it.  Then `st_intersects`, `st_disjoint`, `st_contains`, `st_within`, `st_covers` and `st_coveredby` answer
from four comparisons, with the same result (see [The Stored Bounding Box](st_bbox.md#the-stored-bounding-box)).  A pair of polygons gives an error that points to the operators
([geo_de9im_staged](../operators/geo_de9im.md)).  For whole layers use [geo_locate](../operators/geo_locate.md).

In a native `join`, `on st_within(P.p, M.g)` works but is a nested loop: every point is tested against every
polygon.  Putting a test on the bounding boxes in the `on` condition first (see [geo_bbox](../functions/geo_geometry.md#geo_bbox))
leaves only the candidate pairs for the exact test.  A stored bbox does the same inside the predicate, without
writing the boxes in the condition; the join still visits every pair, four comparisons each.

| Function | Returns |
|---|---|
| [`st_intersects`](#st_intersects) | bool |
| [`st_disjoint`](#st_disjoint) | bool |
| [`st_contains`](#st_contains) | bool |
| [`st_within`](#st_within) | bool |
| [`st_covers`](#st_covers) | bool |
| [`st_coveredby`](#st_coveredby) | bool |
| [`st_containsproperly`](#st_containsproperly) | bool |
| [`st_relatematch`](#st_relatematch) | bool |

The common uses below read three small files: a park drawn as a rough rectangle, a piece of the agricultural zone,
and points (charging stations, weather stations, schools) given by longitude and latitude.

```mdtest-input parc.json
{"name":"Parc national de la Jacques-Cartier","g":{"type":"Polygon","coordinates":[[[-71.55,47.05],[-71.25,47.05],[-71.25,47.45],[-71.55,47.45],[-71.55,47.05]]]}}
```
```mdtest-input zone-agricole.json
{"name":"Saint-Augustin-de-Desmaures","g":{"type":"Polygon","coordinates":[[[-71.5,46.72],[-71.4,46.72],[-71.4,46.78],[-71.5,46.78],[-71.5,46.72]]]}}
```
```mdtest-input lieux.json
{"id":1,"kind":"charging station","place":"Stoneham","lon":-71.37,"lat":47.0}
{"id":2,"kind":"charging station","place":"Parc national de la Jacques-Cartier","lon":-71.39,"lat":47.25}
{"id":3,"kind":"weather station","place":"Saint-Augustin-de-Desmaures","lon":-71.45,"lat":46.75}
{"id":4,"kind":"weather station","place":"Parc national de la Jacques-Cartier","lon":-71.25,"lat":47.3}
{"id":5,"kind":"school","place":"Saint-Augustin-de-Desmaures","lon":-71.46,"lat":46.74}
{"id":6,"kind":"school","place":"L'Ancienne-Lorette","lon":-71.36,"lat":46.79}
```

## st_intersects

```
st_intersects(a geometry, b geometry) -> bool
```

PostGIS: `ST_Intersects(geomA, geomB)`.

True when the point is inside the polygon or on its boundary (or the two points are equal).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,true]
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

Which charging stations are in the park, its boundary included?

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, l.place FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE l.kind = 'charging station' AND st_intersects(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{id:2,place:"Parc national de la Jacques-Cartier"}
```

This is the usual "is this point in this area?" test.  For many points against many polygons, use [geo_locate](../operators/geo_locate.md).

## st_disjoint

```
st_disjoint(a geometry, b geometry) -> bool
```

PostGIS: `ST_Disjoint(geomA, geomB)`.

`not st_intersects(a, b)`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_disjoint({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.1, 46.85))"
```
```mdtest-output
true
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

Which weather stations are outside the agricultural zone?

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, l.place FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/zone-agricole.json' AS z
  WHERE l.kind = 'weather station' AND st_disjoint(z.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{id:4,place:"Parc national de la Jacques-Cartier"}
```

## st_contains

```
st_contains(a geometry, b geometry) -> bool
```

PostGIS: `ST_Contains(geomA, geomB)`.

True when point `b` is in the interior of polygon `a`: false on the boundary, as in OGC and PostGIS.  A point never contains a polygon.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,false]
```

On projected coordinates (EPSG:32198, metres), the same exact test, on a centimetre grid:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'Polygon',coordinates:[[[-512345.,1234567.],[-201234.,1301234.],[-150321.,1650123.],[-480111.,1700456.],[-512345.,1234567.]]]} | values [st_contains(this, st_point(-300000., 1500000.)), st_contains(this, st_point(-520000., 1500000.)), st_contains(this, st_point(-201234., 1301234.))]"
```
```mdtest-output
[true,false,false]
```

### Common uses

![Map of Maniwaki: the flood zones of the BDZI (0–20 and 20–100 years) along the Gatineau and the Désert, and the schools of the MRC de La Vallée-de-la-Gatineau: 5 inside a zone, 3 within 100 m of one, 5 farther](../../images/maps/flood-schools-maniwaki.svg)

<small>Data: Base de données des zones à risque d'inondation (BDZI), Ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified. Not the official regulatory flood map; not endorsed by the Government of Québec.</small><br>
<small>Data: Localisation des établissements d'enseignement du réseau scolaire au Québec, Ministère de l'Éducation and Ministère de l'Enseignement supérieur (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: location and type only.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

Around Maniwaki, where the Rivière Désert meets the Gatineau, 5 of the 13 schools of the MRC in the frame stand
inside a flood zone and 3 more within 100 m of one: the 5 share 2 buildings, both on the low ground of the
confluence.  A school is in the MRC when one of its municipalities contains it; it is in a zone when the zone
contains it (`st_contains`), near one when it is within 100 m (`st_dwithin`, metres on the ellipsoid).  The query
of the map, on the extracts of `data/` (several schools of a building are counted one by one):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  WITH s AS (
    SELECT s.lon, s.lat, s.level FROM '../../../../data/meq/maniwaki.jsonl' AS s CROSS JOIN '../../../../data/sda/maniwaki.jsonl' AS m
    WHERE m.mrc = '83' AND s.lon BETWEEN -76.03 AND -75.89 AND s.lat BETWEEN 46.35 AND 46.405
      AND st_contains(m.geometry, st_point(s.lon, s.lat))),
  c AS (
    SELECT s.lon, s.lat, s.level,
           max(CASE WHEN st_contains(z.geometry, st_point(s.lon, s.lat)) THEN 2
                    WHEN st_dwithin(z.geometry, st_point(s.lon, s.lat), 100.0) THEN 1 ELSE 0 END) AS k
    FROM s CROSS JOIN '../../../../data/bdzi/maniwaki.jsonl' AS z GROUP BY s.lon, s.lat, s.level)
  SELECT CASE k WHEN 2 THEN 'inside' WHEN 1 THEN 'within 100 m' ELSE 'farther' END AS class, count(*) AS schools
  FROM c GROUP BY k ORDER BY k DESC"
```
```mdtest-output
{class:"inside",schools:5}
{class:"within 100 m",schools:3}
{class:"farther",schools:5}
```

The map is drawn by [`scripts/maps/flood-schools.sh`](../../scripts/maps/flood-schools.sh) (`sh
doc/book-spatial/src/scripts/maps/flood-schools.sh data map.svg` at the root of the repository), from the extracts
that [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) downloads and writes to `data/`; the
SVG itself comes from `st_assvg` (see [Output](st_output.md)).

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

Which places lie strictly inside the park?  Station 4 sits on its eastern limit (-71.25), so it is left out.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, l.kind FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE st_contains(p.g, st_point(l.lon, l.lat)) ORDER BY id"
```
```mdtest-output
{id:2,kind:"charging station"}
```

## st_within

```
st_within(a geometry, b geometry) -> bool
```

PostGIS: `ST_Within(geomA, geomB)`.

`st_contains(b, a)`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_within(st_point(-71.25, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

Tag each school with whether it is within the agricultural zone (pipe syntax, the zone read once with a join):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/lieux.json' | where kind == 'school'
  | cross join (from '$HOME/zone-agricole.json') as {l, z}
  | values {id:l.id, in_zone:st_within(st_point(l.lon, l.lat), z.g)} | sort id"
```
```mdtest-output
{id:5,in_zone:true}
{id:6,in_zone:false}
```

## st_covers

```
st_covers(a geometry, b geometry) -> bool
```

PostGIS: `ST_Covers(geomA, geomB)`.

True when point `b` is in polygon `a` or on its boundary.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_covers({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))"
```
```mdtest-output
true
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

Count the places in the park, boundary included: station 4 on the limit now counts, as against `st_contains`.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT count(*) AS places FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE st_covers(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{places:2}
```

Use `st_covers` rather than `st_contains` when a point on a limit belongs to the area, as a station on a park boundary usually does.

## st_coveredby

```
st_coveredby(a geometry, b geometry) -> bool
```

PostGIS: `ST_CoveredBy(geomA, geomB)`.

`st_covers(b, a)`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_coveredby(st_point(-71.2, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

Add a field `in_park` to every place, true on the boundary as well:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT l.id, st_coveredby(st_point(l.lon, l.lat), p.g) AS in_park
  FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p ORDER BY id"
```
```mdtest-output
{id:1,in_park:false}
{id:2,in_park:true}
{id:3,in_park:false}
{id:4,in_park:true}
{id:5,in_park:false}
{id:6,in_park:false}
```

## st_containsproperly

```
st_containsproperly(a geometry, b geometry) -> bool
```

PostGIS: `ST_ContainsProperly(geomA, geomB)`.

For a point, the same as `st_contains`: the point is in the interior.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_containsproperly({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85))"
```
```mdtest-output
true
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

For a point the same answer as `st_contains`; a quick check that no school is in the park:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT count(*) AS schools FROM '$HOME/lieux.json' AS l CROSS JOIN '$HOME/parc.json' AS p
  WHERE l.kind = 'school' AND st_containsproperly(p.g, st_point(l.lon, l.lat))"
```
```mdtest-output
{schools:0}
```

## st_relatematch

```
st_relatematch(im string, pattern string) -> bool
```

PostGIS: `ST_RelateMatch(matrix, pattern)`.

True when the DE-9IM matrix `im` matches `pattern` (characters `T`, `F`, `*`, `0`, `1`, `2`), for instance on the output of [geo_de9im_staged](../operators/geo_de9im.md).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_relatematch('212101212', 'T*T***T**'), st_relatematch('FF2F11212', 'T********')]"
```
```mdtest-output
[true,false]
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

Name the relation of pairs of areas from their DE-9IM matrices (as [geo_de9im_staged](../operators/geo_de9im.md) gives them): a protected area that overlaps the agricultural zone, one that only touches it, one inside it.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {pair:'park / farm zone', im:'212101212'}, {pair:'reserve / farm zone', im:'FF2F11212'}, {pair:'wetland / farm zone', im:'2FF1FF212'}
  | values {pair, overlaps:st_relatematch(im, 'T*T***T**'), touches:st_relatematch(im, 'F***T****'), within:st_relatematch(im, 'T*F**F***')}"
```
```mdtest-output
{pair:"park / farm zone",overlaps:true,touches:false,within:false}
{pair:"reserve / farm zone",overlaps:false,touches:true,within:false}
{pair:"wetland / farm zone",overlaps:false,touches:false,within:true}
```

The patterns are those of the OGC predicates: overlaps `T*T***T**` (for two areas), touches `F***T****` (one of three patterns), within `T*F**F***`.

## In SQL

The same functions in a SQL query, on this file:

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_intersects(g, st_point(-71.25, 46.85)) AS meets FROM '$HOME/places.json' WHERE id <> 2 ORDER BY id"
```
```mdtest-output
{id:1,meets:true}
{id:3,meets:true}
```

The `WHERE` leaves out the road: a line against a point is not a supported pair, and its row would carry the error
`st: only point x point and point x polygon here…` rather than stop the query.  The stop is the tested point itself,
and two equal points intersect.

## See also

- [geo_locate](../operators/geo_locate.md), [geo_de9im_staged](../operators/geo_de9im.md)
- PostGIS [Spatial Relationships](https://postgis.net/docs/reference.html#Spatial_Relationships)
