# Joining on a Spatial Predicate

The most common spatial query joins two layers on a relation: which region holds each point, which zones lie
within which region.  It is an ordinary join whose condition is a test on the shapes instead of an equality of
keys (see [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) for the idea).  Written naively, it tests every
pair; the work is in testing only the pairs whose boxes meet.  This page shows the query three ways, from the
simplest to the one that scales: a predicate in the join condition, the boxes added to the condition, and the
SuperDB way, an index made of tables and a join on equal keys.  In the SuperDB book, see the
[join](https://superdb.org/super-sql/operators/join.html) operator, the SQL
[JOIN](https://superdb.org/super-sql/sql/join.html), and
[Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition).

> [!NOTE]
> **For PostGIS users.**  PostGIS writes the query as an ordinary join whose condition is a function call, and
> lets the planner use the index:
>
> ```sql
> CREATE INDEX ON regions USING GIST (geom);
>
> SELECT p.pid, m.name
> FROM points AS p
> JOIN regions AS m ON ST_Contains(m.geom, p.geom);
> ```
>
> The planner sees `ST_Contains`, which carries a hidden `&&` (the boxes overlap) test, and turns the join into a
> search of the GiST index (an R-tree of the regions' bounding boxes) for each point, then the exact test in GEOS
> on each candidate.  The query says *what*; the index and the planner decide *how*.  SuperDB has no planner for
> that kind of condition, so the extension spells out the steps.

## A Predicate in the Join Condition

The extension has the predicate as a scalar function,
[spatial.contains](super-sql/functions/st_predicates.md), and SuperDB accepts it
in a join condition.  The examples use two adjacent squares and four points:
inside West, on the shared side, outside both, inside East.

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input pts.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.2,"lat":46.85}
{"pid":3,"lon":-71.15,"lat":46.95}
{"pid":4,"lon":-71.12,"lat":46.81}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_bands" "fid geo_boxes" "fid regions" "pid pts"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use pts ~/pts.json
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p JOIN regions AS m
    ON spatial.contains(m.geometry, spatial.point(p.lon, p.lat))
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

The result is right (point 2, on the boundary, is not *contained*; PostGIS
gives the same answer), but the work is not.  A join whose
condition is not an equality runs as a **nested loop**: every point is
tested against every region, and each test reads all the edges of the
polygon.  There is no index for the planner to find.

### First Improvement: the Boxes in the Condition

The box test can be written out in the condition.  With the boxes computed
once per region, most pairs are rejected by four comparisons, and the
exact test only needs to run on the candidates.  There are two ways to
write it.

**With `AND`.**  The form most SQL users write first:

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p
  JOIN (SELECT name, geometry, spatial.xmin(geometry) AS x0, spatial.xmax(geometry) AS x1,
               spatial.ymin(geometry) AS y0, spatial.ymax(geometry) AS y1 FROM regions) AS m
    ON p.lon >= m.x0 AND p.lon <= m.x1 AND p.lat >= m.y0 AND p.lat <= m.y1
       AND spatial.intersects(m.geometry, spatial.point(p.lon, p.lat))
  ORDER BY pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

and in pipe syntax:

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from pts
  | join (from regions | values {name, geometry,
                             x0:spatial.xmin(geometry), x1:spatial.xmax(geometry),
                             y0:spatial.ymin(geometry), y1:spatial.ymax(geometry)}) as {P, M}
    on P.lon >= M.x0 and P.lon <= M.x1 and P.lat >= M.y0 and P.lat <= M.y1
       and spatial.intersects(M.geometry, spatial.point(P.lon, P.lat))
  | values {pid:P.pid, name:M.name}
  | sort pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

(`spatial.intersects` keeps point 2, on the boundary of both squares.)  The
result is right, but SuperDB's
[`and`](https://superdb.org/super-sql/expressions/logic.html) does **not**
short-circuit: SuperDB evaluates an expression on a whole vector of rows at
once, and the vector `and` evaluates both of its sides on every row.  The
exact test therefore still runs on every pair, those rejected by the boxes
included.  (A short-circuit `and` has been proposed to the SuperDB team; it
is not available: see [Future Directions](intro.md#future-directions).)

**Today: a conditional.**  A
[conditional](https://superdb.org/super-sql/expressions/conditional.html)
evaluates each branch only on the rows that take it, so the exact test only runs where the boxes meet.
In SQL, with `CASE`:

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p
  JOIN (SELECT name, geometry, spatial.xmin(geometry) AS x0, spatial.xmax(geometry) AS x1,
               spatial.ymin(geometry) AS y0, spatial.ymax(geometry) AS y1 FROM regions) AS m
    ON CASE WHEN p.lon >= m.x0 AND p.lon <= m.x1 AND p.lat >= m.y0 AND p.lat <= m.y1
            THEN spatial.intersects(m.geometry, spatial.point(p.lon, p.lat)) ELSE false END
  ORDER BY pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

and in pipe syntax, with `? :`:

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from pts
  | join (from regions | values {name, geometry,
                             x0:spatial.xmin(geometry), x1:spatial.xmax(geometry),
                             y0:spatial.ymin(geometry), y1:spatial.ymax(geometry)}) as {P, M}
    on (P.lon >= M.x0 and P.lon <= M.x1 and P.lat >= M.y0 and P.lat <= M.y1)
       ? spatial.intersects(M.geometry, spatial.point(P.lon, P.lat)) : false
  | values {pid:P.pid, name:M.name}
  | sort pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

Both forms are still nested loops: the box test is cheap, but it is made
for every pair.  The same holds for `where`: a cheap filter in one `where`
followed by the expensive one in a second `where` tests only the rows that
pass the first.

### The SuperDB Way: an Index Made of Tables, a Join on Equal Keys

A join on *equal keys* is what SuperDB runs well: a hash join over whole
columns.  The extension therefore turns the spatial index into tables, and
the predicate into joins on keys:
1. **prepare** the polygons once,
   [spatial.prepare_locate](super-sql/operators/geo_locate.md): their boxes get
   keys in a multilevel grid (table `geo_boxes`), and their edges are cut
   into horizontal bands (table `geo_bands`).  These prepared datasets play
   the part of a spatial index (PostGIS's `CREATE INDEX … USING GIST`);
2. **locate** the points, [spatial.locate](super-sql/operators/geo_locate.md):
   each point meets the boxes of its grid cells (the index search), then
   the edges of the candidate polygons in its band (the exact test, a
   crossing count in integers).  It outputs `{pid, fid, loc}`, `loc` 1 inside
   and 2 on the boundary;
3. **join** the result with the rest of the table on `fid`, an ordinary
   equality join.

```mdtest-command dir=lib
super db -attach ~/lake -o /dev/null -c "import spatial from regions | values {layer:'regions', fid, geometry} | spatial.prepare_locate"
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM (FROM pts | spatial.locate 'regions') AS p
  JOIN regions AS m ON p.fid = m.fid
  WHERE p.loc = 1
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

`spatial.locate` itself returns point 2 twice, once per square, with `loc` 2:
`WHERE p.loc = 1` gives the answer of `spatial.contains`, and without it the
query gives that of `spatial.intersects`.  Point 3 lies in no box and gets no
row at all: a point in no polygon is missing from the output, not returned
with a null `fid`.

The spatial step yields keys (`pid`, `fid`), and everything else about the
points and the regions comes back by joins on those keys: the
geometry never travels with the attributes.

### Which Form to Use

The forms differ in how much work they do, not in their result.  The
scalar predicate in `ON`, with or without the boxes, is a nested loop: its
work grows as points × polygons, and each exact test reads all the edges of
its polygon (`spatial.contains` is written in SuperSQL).  That suits a few
hundred points and a few polygons.  The box test spares most exact tests,
but only when it is written as a conditional, and it is still made for
every pair.

Prepare and locate does work in proportion to the points, to the candidate
polygons of each point (those whose box holds it) and to the edges of each
candidate in the point's band.  For ordinary layers, whose boxes overlap
little and whose boundaries are not extremely detailed, that is close to
linear in the size of the inputs; it grows when many boxes overlap (nested
or long, thin polygons) or when boundaries carry very many edges.  For
layers, prepare and locate.

## Polygons Against Polygons

The zones that lie within a region: two layers of polygons.

> [!NOTE]
> **For PostGIS users.**  The same query in PostGIS:
>
> ```sql
> SELECT z.fid, m.name
> FROM zones AS z
> JOIN regions AS m ON ST_Within(z.geom, m.geom);
> ```

The extension has no scalar predicate for two polygons (`spatial.within` of two
polygons returns an error that points to the operators): a polygon pair can
cost as much as all the edges of both.  The steps are the same as for
points:
1. **prepare** both layers, [spatial.prepare](super-sql/operators/geo_prepare.md);
2. **candidates**: the pairs whose boxes meet, a join on the table
   `geo_boxes` (a box join; the grid keys of `spatial.prepare` do the same for
   large layers);
3. **predicate**: [spatial.relate](super-sql/operators/geo_relate.md) turns the
   pairs `{a, b}` into `{a, b, intersects, within}`, from the contacts of
   their edges ([spatial.contacts](super-sql/operators/geo_relate.md), computed
   once for the two layers);
4. **join** with the attributes on the keys.

Layer `zones`: a rectangle across both squares (1), a small square inside West
(2), a square far away (3).

```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a contacts" \
         "fid regions" "fid zones"; do
  super db -attach ~/lake2 create -q -orderby $t
done
super db -attach ~/lake2 load -q -use regions ~/regions.json
super db -attach ~/lake2 load -q -use zones ~/zones.json
for l in regions zones; do
  super db -attach ~/lake2 -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare"
done
super db -attach ~/lake2 -o /dev/null -c "import spatial spatial.contacts 'zones', 'regions' | load contacts"
super db -attach ~/lake2 -s -c "import spatial
  SELECT z.fid AS a, m.fid AS b
  FROM geo_boxes AS z JOIN geo_boxes AS m
    ON z.x0 <= m.x1 AND z.x1 >= m.x0 AND z.y0 <= m.y1 AND z.y1 >= m.y0
  WHERE z.layer = 'zones' AND m.layer = 'regions'
  | spatial.relate 'zones', 'regions'
  | where within
  | fork (pass) (from regions)
  | join as {R, M} on R.b = M.fid
  | values {zone:R.a, region:M.name}"
```
```mdtest-output
{zone:2,region:"West"}
```

Zone 1 intersects both squares but lies within neither; zone 3 has no
candidate.  For the other predicates (`ST_Touches`, `ST_Overlaps`, the full
`ST_Relate` matrix), replace step 3 with
[spatial.de9im_staged](super-sql/operators/geo_de9im.md); for the area of the
intersections (`ST_Area(ST_Intersection(…))`), with
[spatial.intersection_area](super-sql/operators/geo_intersection_area.md).

## Side by Side

| | PostGIS | Extension |
|---|---|---|
| Index | `CREATE INDEX … USING GIST`, kept up to date | prepare operators: ordinary tables, built again after a change |
| Candidates | R-tree search, chosen by the planner | join on grid keys or on boxes, written in the query |
| Exact test | GEOS, floating point | operators on integers (1e-7 degree), exact |
| Attributes | in the same row as the geometry | joined back on `fid` / `pid` |
| Predicate in `ON` | uses the index | nested loop: small inputs only |
