# geo_makevalid

*Multi-step operation (a driver script)*

the repair of invalid polygons, as PostGIS `ST_MakeValid` (its default method, "linework")

## Synopsis

```
sh scripts/geo-makevalid.sh INPUT OUTPUT
```
```
INPUT   {fid, geometry (Polygon or MultiPolygon, degrees)}, any format super reads
OUTPUT  BSUP {fid, geometry: MultiPolygon, degrees, on the 1e-7 degree grid}; a feature with no area gets no row;
        a geometry null or absent, not valid, or of another kind: {fid, geometry: the error {message, on}}
        (2.0; 1.x left it out)
```

Library: `geo-repair.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` and `st-extra.spq`) with the overlay (`geo-overlay.spq`, run by `geo-overlay.sh`).  `$SUPER` names the
SuperDB binary, `$GEO_LIB` the library, `GEO_WORK=DIR` keeps the work files.

## Description

The first step, the operator `spatial.makevalid_segments` (rows `{fid, geometry}` -> the segments of every ring), gives
for a geometry that is not valid, or not a Polygon or MultiPolygon, the error `{message, on}` as the row itself; a
null or empty geometry gives no row.  The driver takes out before it the geometries that are null, not valid or
of another kind, and gives each as `{fid, geometry: the error}` (above).

The rings of each feature are taken as they are (no orientation forced, no ring dropped), cut where they cross,
touch or overlap (the overlay's snap rounding), and the faces that the rings go around an odd number of times are
kept:

- a bow tie gives its two lobes;
- a hole outside its shell becomes a polygon of its own;
- two holes that overlap leave their common part filled;
- a spike or a ring of no area disappears;
- the parts of a MultiPolygon that overlap: their common part is a hole (even-odd), as with GEOS.

The result is valid, which is not the same as the shape intended: overlapping parts of a MultiPolygon lose their
common area (it becomes a hole), and a hole outside its shell becomes a polygon of its own.  Compare the areas
before and after the repair.  PostGIS also keeps the parts that collapse to lines or points (a GeometryCollection); here
only the polygons are kept, as `ST_CollectionExtract(ST_MakeValid(g), 3)`.  On these cases and others, the areas
are those of GEOS, with no difference.

---

A bow tie, a hole outside its shell, and a spike:

```mdtest-input invalid.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.01,0.01],[0.01,0],[0,0.01],[0,0]]]}}
{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.01,0],[0.01,0.01],[0,0.01],[0,0]],[[0.02,0.02],[0.03,0.02],[0.03,0.03],[0.02,0.03],[0.02,0.02]]]}}
{"fid":3,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.01,0],[0.01,0.01],[0.02,0.01],[0.01,0.01],[0,0.01],[0,0]]]}}
```

```mdtest-command dir=lib
sh ../scripts/geo-makevalid.sh ~/invalid.json ~/v.bsup 2> /dev/null
super -s -c "values {fid, polygons:len(geometry.coordinates), points:[unnest geometry.coordinates | values len(this[0])]}" ~/v.bsup
```
```mdtest-output
{fid:1,polygons:2,points:[4,4]}
{fid:2,polygons:2,points:[5,5]}
{fid:3,polygons:1,points:[5]}
```

`points` counts the positions of each outer ring, the closing one included: two triangles, two squares, one square.
The bow tie's crossing, (0.005, 0.005), becomes a vertex of both triangles, as in GEOS; a crossing that falls
between grid points is rounded to the 1e-7 degree grid.  The spike from (0.01, 0.01) to (0.02, 0.01) is gone.

## See also

- [spatial.validate](../operators/geo_validate.md), which finds the invalid polygons
- [geo_overlay](geo_overlay.md), whose noding and face classification it uses
- PostGIS [ST_MakeValid](https://postgis.net/docs/ST_MakeValid.html)
