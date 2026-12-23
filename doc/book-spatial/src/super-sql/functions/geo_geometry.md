# Polygon Helpers

*Functions*

normalising a polygon to a multipolygon, and its bounding box

## Synopsis

```
geo_to_multipolygon(g geometry) -> MultiPolygon
geo_bbox(g Polygon | MultiPolygon) -> {xmin, ymin, xmax, ymax: float64}
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalents: `ST_Multi(geom)`, `Box2D(geom)` / `ST_XMin` …

## Description

<a id="geo_to_multipolygon"></a>`geo_to_multipolygon` turns a `Polygon` into a `MultiPolygon` of one part, keeps
a `MultiPolygon` as it is and null as null; anything else is an error.  One geometry type per table avoids mixed
types (`Polygon | MultiPolygon`) in the operators.

<a id="geo_bbox"></a>`geo_bbox` is the bounding box of a polygon or multipolygon, as a record (null for null; an error for another type or an empty polygon).
Put its fields next to the geometry (`{...this, ...geo_bbox(geometry)}`) and a test on boxes becomes four
comparisons, which a `join` can use before an exact test.

For a whole file of polygons, the operator [geo_polygons](../operators/geo_utilities.md#geo_polygons) applies both
and adds a unique `fid`.

Differences from PostGIS: the box is a record in degrees, not a `box2d` type.

## Examples

---

Both functions as scalars, in SQL:

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  SELECT code, geo_to_multipolygon(geometry).type AS type, geo_bbox(geometry).xmax AS xmax
  FROM '$HOME/polys.json' ORDER BY code"
```
```mdtest-output
{code:"E",type:"MultiPolygon",xmax:-71.1}
{code:"W",type:"MultiPolygon",xmax:-71.2}
```

---

The extent of a layer, from the boxes and SuperSQL's own aggregates:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values geo_bbox(geometry)
  | aggregate xmin:=min(xmin), ymin:=min(ymin), xmax:=max(xmax), ymax:=max(ymax)" ~/polys.json
```
```mdtest-output
{xmin:-71.3,ymin:46.8,xmax:-71.1,ymax:46.9}
```

The extent is exact: the minimum of the minimums and the maximum of the maximums.  Like every box here, it is the
minimum and maximum of the longitudes: a polygon that crosses the antimeridian (179.9° to -179.9°) gets a box from
-179.9 to 179.9, nearly the whole world.

## See also

- [geo_polygons, geo_box_cells, geo_point_cells](../operators/geo_utilities.md), [st_xmin, st_envelope](st_bbox.md), [st_multi](st_constructors.md#st_multi)
