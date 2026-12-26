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

## At a Glance

| | |
|---|---|
| Units | `m2` in square metres on the WGS 84 ellipsoid; `pa`, `pb` shares between 0 and 1; `m` in metres |
| Coordinate assumption | longitude and latitude |
| Edge cases | pairs whose boundaries only touch: 0; pairs that do not meet: no row; a polygon across the antimeridian, or whose parts overlap: an error in place of the row |
| Limitations | runs under `super db`, on layers prepared once; polygons that overlap within a layer count the same land twice in the shares |
| Related | [geo_area](geo_area.md) for the area of each polygon, [geo_overlay](../multi-step/geo_overlay.md) to build the intersections as polygons |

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
- the coordinates must be longitude and latitude: `geo_prepare_area` and `geo_prepare_lines` refuse a polygon or a
  line in projected coordinates with an error that names it (see [geo_prepare](geo_prepare.md));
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

## Common uses

*Speed at scale: [Joins and relations](../../benchmarks.md#joins-and-relations) in Benchmarks.*

Two regional county municipalities (MRC) north of Québec City and five protected or recreation areas, all drawn
as rough rectangles: the national park straddles the two MRC, Mont-Sainte-Anne lies inside La Côte-de-Beaupré,
Duchesnay crosses the western limit of La Jacques-Cartier, the Montmorency falls are outside both, and the
Plage-Jacques-Cartier park touches La Jacques-Cartier along its southern limit.

```mdtest-input mrc.json
{"fid":10,"name":"La Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.6,46.85],[-71.25,46.85],[-71.25,47.3],[-71.6,47.3],[-71.6,46.85]]]]}}
{"fid":11,"name":"La Côte-de-Beaupré","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.9],[-70.6,46.9],[-70.6,47.4],[-71.25,47.4],[-71.25,46.9]]]]}}
```
```mdtest-input aires.json
{"fid":1,"name":"Parc national de la Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.55,47.05],[-71.1,47.05],[-71.1,47.25],[-71.55,47.25],[-71.55,47.05]]]]}}
{"fid":2,"name":"Mont-Sainte-Anne","geometry":{"type":"MultiPolygon","coordinates":[[[[-70.95,47.05],[-70.85,47.05],[-70.85,47.12],[-70.95,47.12],[-70.95,47.05]]]]}}
{"fid":3,"name":"Station touristique Duchesnay","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.68,46.86],[-71.58,46.86],[-71.58,46.89],[-71.68,46.89],[-71.68,46.86]]]]}}
{"fid":4,"name":"Parc de la Chute-Montmorency","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.16,46.88],[-71.14,46.88],[-71.14,46.895],[-71.16,46.895],[-71.16,46.88]]]]}}
{"fid":5,"name":"Parc de la Plage-Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.45,46.82],[-71.4,46.82],[-71.4,46.85],[-71.45,46.85],[-71.45,46.82]]]]}}
```
And two rivers, drawn as lines:

```mdtest-input rivieres.json
{"fid":21,"name":"Rivière Jacques-Cartier","geometry":{"type":"MultiLineString","coordinates":[[[-71.4,47.35],[-71.45,47.1],[-71.55,46.9],[-71.75,46.68]]]}}
{"fid":22,"name":"Rivière Montmorency","geometry":{"type":"MultiLineString","coordinates":[[[-71.1,47.3],[-71.15,47.1],[-71.15,46.89]]]}}
```

Load and prepare them in the database of the examples:

```mdtest-command dir=lib
I="-I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq"
for t in "fid mrc" "fid aires" "fid rivieres"; do super db -attach ~/lake create -q -orderby $t; done
for l in mrc aires rivieres; do super db -attach ~/lake load -q -use $l ~/$l.json; done
for l in mrc aires; do
  super db -attach ~/lake $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare_area"
done
super db -attach ~/lake $I -o /dev/null -c "from rivieres | values {layer:'rivieres', fid, geometry} | geo_prepare_lines"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'aires', 'mrc' | load geo_across"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'rivieres', 'mrc' | load geo_across"
super db -attach ~/lake -s -c "from geo_across | count()"
```
```mdtest-output
48
```

---

**How many km² of the national park lie in each MRC?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_intersection_area 'aires', 'mrc' | where a == 1 | values {mrc:b, km2:round(m2 / 1e4) / 100} | sort mrc"
```
```mdtest-output
{mrc:10,km2:505.9}
{mrc:11,km2:252.95}
```

---

**What share of each MRC is protected?**  `pb` is the share of the MRC covered by each area; add them up by MRC:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_area_shares 'aires', 'mrc'
  | aggregate km2:=sum(m2) / 1e6, share:=sum(pb) by b
  | values {mrc:b, km2:round(km2), pct:round(share * 1000) / 10} | sort mrc"
```
```mdtest-output
{mrc:10,km2:511.,pct:38.4}
{mrc:11,km2:312.,pct:11.4}
```

The areas do not overlap each other here; where they do (a park and a wildlife reserve), merge them first ([geo_overlay](../multi-step/geo_overlay.md)) or the shares count the same land twice.

---

**How many km of each river run through each MRC?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_length_in 'rivieres', 'mrc' | values {river:a, mrc:b, km:round(m / 100) / 10} | sort river, mrc"
```
```mdtest-output
{river:21,mrc:10,km:52.5}
{river:22,mrc:11,km:44.8}
```

Only the parts inside an MRC have a row: the upper course of the Jacques-Cartier, north of 47.3°, and its lower
course, south-west of La Jacques-Cartier, are in no MRC of this example.

## See also

- PostGIS [ST_Intersection](https://postgis.net/docs/ST_Intersection.html), [ST_Area](https://postgis.net/docs/ST_Area.html)
- [geo_prepare](geo_prepare.md), [geo_area](geo_area.md), [geo_de9im_staged](geo_de9im.md)
