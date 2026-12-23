# geo_intersection_area

*Operator*

area of the intersections of two polygon layers, and length of lines inside polygons

## Synopsis

```
geo_prepare_area
geo_prepare_lines
geo_crossings <la>, <lb>
geo_intersection_area <la>, <lb>
geo_area_shares <la>, <lb>
geo_length_in <la>, <lb>
```
```
geo_crossings          output: rows to load into geo_across
geo_intersection_area  output: {a: int64, b: int64, m2: float64}
geo_area_shares        output: {a: int64, b: int64, m2: float64, pa: float64, pb: float64}
geo_length_in          output: {a: int64, b: int64, m: float64}
```

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq`.  PostGIS equivalents:
`ST_Area(ST_Intersection(a, b)::geography)`, `ST_Length(ST_Intersection(line, polygon)::geography)`.

## Description

`geo_intersection_area <la>, <lb>` gives, for every polygon `a` of layer `<la>` and `b` of layer `<lb>` whose
boxes meet, the geodesic area of a ∩ b in m² (WGS 84).  Pairs whose boundaries only touch get 0; pairs that do
not meet give no row.

The intersection is never built.  With every ring oriented interior on the left, the boundary of a ∩ b is the
part of a's boundary inside b plus the part of b's boundary inside a.  Its area is the sum of the geodesic
trapezoids (Karney's S12, as [geo_area](geo_area.md)) of those pieces.  Shared vertices and shared edges are settled
by a symbolic perturbation, so every test stays exact in `int64` and no intersection point is rounded.

`geo_area_shares` adds the share of each polygon that the intersection covers: `pa = m2 / area(a)`,
`pb = m2 / area(b)`.  This is what area-weighted interpolation needs: a value of a goes to b in proportion `pa`.

`geo_length_in <la>, <lb>` gives, for every line `a` of layer `<la>` (prepared with `geo_prepare_lines`) and polygon
`b` of layer `<lb>`, the geodesic length in metres of the part of a inside b, when it is not 0.

The steps, each a query:
1. prepare each polygon layer with `geo_prepare_area`, or a line layer with `geo_prepare_lines` (see
   [geo_prepare](geo_prepare.md));
2. load `geo_crossings <la>, <lb>` into the table `geo_across`;
3. run `geo_intersection_area`, `geo_area_shares` or `geo_length_in`.

Differences from PostGIS:
- whole layers at once, from a join on the boxes, not one pair at a time;
- a piece of line lying on a polygon boundary goes to one side only, so the lengths of a line in polygons that
  tile the plane add up to its length (`ST_Intersection` keeps it in both polygons);
- the pieces are cut with edges straight in longitude and latitude (as `geometry`); their area is then measured as
  by [geo_area](geo_area.md), each edge taken as a geodesic.  On
  real polygon layers, the areas agree with a native implementation (GEOS intersection, GeographicLib area) to
  a few square metres, and lengths of lines to a few millimetres;
- the polygons should be valid.  An edge and its exact reverse in one polygon (two parts that share an edge, a hole
  and the island that fills it, a spike) are left out in pairs, and the ring is followed piece by piece, so that
  polygon is measured as the union of its parts (as `ST_Union` gives it; not `ST_MakeValid`, whose parity rule
  makes an island in a hole cancel it).  Parts that share only part of an edge are measured as their union too, to
  about 1e-5 of the area (the shared edges cut the other polygon's edges, whose pieces follow other geodesics: 28,600
  m² in 2,548 km² in the tests).  These checks give an error value in place of a row:
  - the antimeridian: a polygon that reaches both -180 and 180 degrees of longitude (cut there into parts) is
    refused, `geo_intersection_area: polygon b reaches both -180 and 180 degrees of longitude (cut at the
    antimeridian): not supported`; the plane of longitude and latitude keeps its two sides apart, and the area would
    be wrong (`geo_length_in` does not check it);
  - the depth: along a's boundary the crossings of b's boundary alternate between entering and leaving, from the
    depth `_geo_plocate` finds at one of its edge ends (and b's against a); parts that overlap, or a part given twice,
    break it: `geo_intersection_area: depth 2 or -1 in polygon b (crossings that do not alternate between entering
    and leaving)` (the pair, the layer and the fid in its `on`); `geo_length_in` checks the same;
  - the excess: an area of a ∩ b above the smaller polygon by more than 1 % and 1 m² (`a`, `b`, `m2`, `area_a` and
    `area_b` in its `on`).  The 1 % is slack for long edges: a crossing lies on the straight line in longitude and
    latitude, the edge's area is that of its geodesic, so a long edge cut at a crossing does not keep its geodesic
    exactly; a valid pair can exceed the smaller polygon by 0.12 % (a polygon of 4 vertices), as with GEOS and
    SpatiaLite.

  Not seen: a part inside another part of the same polygon that no boundary crosses, both inside the other polygon
  (its area counts twice, in m2 and in the polygon's own area, so the excess does not show it either).  Locating a
  point of every such chain in its own polygon would find it, but doubled the memory on Quebec's municipalities; run
  [geo_validate](geo_validate.md) on layers that may have such parts.  `geo_area_shares` checks the same.

  Memory: the checks add 0 % to 30 % to the peak of the measuring query, mostly the depth located at one edge end
  of every chain that crosses (a second pass of `_geo_plocate`): 2.47 to 2.91 GB on Quebec's 2025 polling sections
  crossed with the federal polling divisions, 1.93 to 2.51 GB on those of 2015, 986 MB to 1.03 GB on the
  municipalities crossed with the regions.

## Examples

---

Layer `regions`: two adjacent squares of 0.1°.  Layer `zones`: a rectangle across both, and a small square inside West.
Layer `rd`: a road that crosses both squares.

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
```
```mdtest-input rd.json
{"fid":1,"geometry":{"type":"MultiLineString","coordinates":[[[-71.35,46.85],[-71.15,46.85],[-71.15,46.95]]]}}
```

```mdtest-command dir=lib
I="-I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq"
super db init -q ~/lake
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo_across" "fid regions" "fid zones" "fid rd"; do
  super db -attach ~/lake create -q -orderby $t
done
for l in regions zones rd; do super db -attach ~/lake load -q -use $l ~/$l.json; done
for l in regions zones; do
  super db -attach ~/lake $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare_area"
done
super db -attach ~/lake $I -o /dev/null -c "from rd | values {layer:'rd', fid, geometry} | geo_prepare_lines"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'zones', 'regions' | load geo_across"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'rd', 'regions' | load geo_across"
super db -attach ~/lake $I -s -c "geo_intersection_area 'zones', 'regions' | values {a, b, ha:round(m2 / 100.0) / 100.0} | sort a, b"
```
```mdtest-output
{a:1,b:1,ha:2543.59}
{a:1,b:2,ha:2543.59}
{a:2,b:1,ha:339.27}
```

Zone 1 is cut in two halves by the shared side; zone 2 lies entirely inside West.

---

<a id="geo_area_shares"></a>The shares, for an area-weighted interpolation (pipe syntax):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_area_shares 'zones', 'regions'
  | values {a, b, pa:round(pa * 1000.0) / 1000.0, pb:round(pb * 1000.0) / 1000.0}
  | sort a, b"
```
```mdtest-output
{a:1,b:1,pa:0.5,pb:0.3}
{a:1,b:2,pa:0.5,pb:0.3}
{a:2,b:1,pa:1.,pb:0.04}
```

Each half of zone 1 (0.05° by 0.06°) covers about 30 % of a 0.1° square, hence `pb` 0.3.  The `pa` of a zone add up to
1 only because the regions cover it entirely: the part of a zone outside every region has no row, and an
interpolation loses its share.

---

<a id="geo_length_in"></a>The length of the road in each region, in SQL:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  SELECT b AS region, round(m) AS metres
  FROM (geo_length_in 'rd', 'regions')
  ORDER BY region"
```
```mdtest-output
{region:1,metres:7627.}
{region:2,metres:9372.}
```

West holds the 0.1° run along 46.85° (7 627 m, as PROJ's `geod` measures it), East the last 0.05° of it plus the climb
to 46.9° (3 813 + 5 558 m).  The parts west of -71.3° and north of 46.9° lie in no region and appear in no row: the two
rows add up to 17.0 km of a 26.4 km road.

## See also

- PostGIS [ST_Intersection](https://postgis.net/docs/ST_Intersection.html), [ST_Area](https://postgis.net/docs/ST_Area.html)
- [geo_prepare](geo_prepare.md), [geo_area](geo_area.md), [geo_de9im_staged](geo_de9im.md)
