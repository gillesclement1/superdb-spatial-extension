# spatial.validate

*Operator*

validity of the polygons of a layer, with the reason, and simplicity

## Synopsis

```
spatial.prepare_valid
spatial.valid_pairs <layer>, <lo>, <hi>
spatial.validate <layer>
```
```
spatial.prepare_valid  input:  {layer: string, fid: int64, geometry: MultiPolygon}
spatial.valid_pairs    output: rows to load into geo_vpairs (polygons lo <= fid < hi)
spatial.validate       output: {fid: int64, valid: bool, reason: string, simple: bool, rep: int64}
```

Library: `geo-rel.spq`, `geo-valid.spq`.  PostGIS equivalents: `ST_IsValid(geom)`, `ST_IsValidReason(geom)`,
`ST_IsSimple(geom)`.

## Description

`spatial.validate <layer>` checks every polygon of a layer against the rules of OGC, and gives the reason of the
first rule broken, with the wording of GEOS (as `ST_IsValidReason`):

| `reason` | Rule broken |
|---|---|
| `Valid Geometry` | none |
| `Ring is not closed` | the first and last positions of a ring differ |
| `Too few points in geometry component` | a ring has fewer than 3 distinct edges once repeated points are dropped |
| `Self-intersection` | two edges cross, or overlap along a length, or an edge goes back on the one before (a spike) |
| `Ring Self-intersection` | a ring touches itself at a point |
| `Hole lies outside shell` | a hole is not inside its shell |
| `Holes are nested` | a hole is inside another hole of the same polygon |
| `Nested shells` | a polygon of a MultiPolygon is inside another one |
| `Interior is disconnected` | the rings of a polygon touch so as to make a cycle |

As in OGC and GEOS, these are allowed: repeated consecutive points (counted in `rep`), a hole touching the shell
or another hole at one point, polygons of a MultiPolygon touching at points, any ring orientation.  `simple` is
`ST_IsSimple`: no ring touches or crosses itself, and none has too few points.

The steps, each a query:
1. `spatial.prepare_valid` loads the tables `geo_vrings`, `geo_vedges`, `geo_vcells`, `geo_vbands` (and the spikes
   into `geo_vpairs`), possibly in batches of `fid` (fewer than 2^20 rings a batch);
2. `spatial.valid_pairs <layer>, <lo>, <hi>` finds the contacts between edges of the polygons `lo <= fid < hi`; load
   them into `geo_vpairs`, in batches too;
3. `spatial.validate <layer>` gives one row per polygon.

Differences from PostGIS:
- every test is exact on the coordinates rounded to 1e-7 degree: rounding can merge two positions closer than
  about 1 cm, which GEOS keeps apart.  The coordinates must be longitude and latitude: `spatial.prepare_valid` refuses
  a polygon in projected coordinates with an error that names it (see [spatial.prepare](geo_prepare.md));
- when several rules are broken, the reason is the most serious in the fixed order of the table, where GEOS gives
  the first it meets;
- whether a ring is inside another is decided by the first of 6 test points (3 positions, 3 edge midpoints) not on
  the other ring.  When all 6 lie on it, the case is undecided and resolved without an error: a hole counts as
  inside its shell, and a ring as not inside another.

## Examples

---

A valid square, a bow tie, a square whose hole lies outside it, and a ring that is not closed:

```mdtest-input p.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,2],[2,0],[0,2],[0,0]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]],[[3,3],[4,3],[4,4],[3,4],[3,3]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2]]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_vrings" "fid geo_vedges" "key geo_vcells" "key geo_vbands" "fid geo_vpairs" "fid p"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use p ~/p.json
super db -attach ~/lake -o /dev/null -c "import spatial from p | values {layer:'p', fid, geometry} | spatial.prepare_valid"
super db -attach ~/lake -o /dev/null -c "import spatial spatial.valid_pairs 'p', 0, 5 | load geo_vpairs"
super db -attach ~/lake -s -c "import spatial spatial.validate 'p' | sort fid"
```
```mdtest-output
{fid:1,valid:true,reason:"Valid Geometry",simple:true,rep:0}
{fid:2,valid:false,reason:"Self-intersection",simple:false,rep:0}
{fid:3,valid:false,reason:"Hole lies outside shell",simple:true,rep:0}
{fid:4,valid:false,reason:"Ring is not closed",simple:true,rep:0}
```

The two edges of the bow tie cross at (1, 1), which is not a vertex: a self-intersection, so it is not simple
either.  The open ring of fid 4 is invalid but still simple: simplicity looks at crossings and point counts, not at
closure.

---

SQL: the invalid polygons only.

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT fid, reason FROM (spatial.validate 'p') WHERE NOT valid ORDER BY fid"
```
```mdtest-output
{fid:2,reason:"Self-intersection"}
{fid:3,reason:"Hole lies outside shell"}
{fid:4,reason:"Ring is not closed"}
```

## See also

- PostGIS [ST_IsValid](https://postgis.net/docs/ST_IsValid.html), [ST_IsValidReason](https://postgis.net/docs/ST_IsValidReason.html),
  [ST_IsSimple](https://postgis.net/docs/ST_IsSimple.html)
- [spatial.prepare](geo_prepare.md)
