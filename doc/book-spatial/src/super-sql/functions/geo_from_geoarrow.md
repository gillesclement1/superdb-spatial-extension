# spatial.from_geoarrow

*Function*

a GeoArrow geometry, as SuperDB reads it from GeoParquet, to GeoJSON

## Synopsis

```
spatial.from_geoarrow(g, type string, digits int, rewind bool) -> geometry
```

Library: `geoarrow.spq` (with `geo-types.spq`, since 2.0).  PostGIS equivalent: none (loading data, as `ogr2ogr -f PostgreSQL` or `shp2pgsql`).

## Description

When GDAL writes the geometry in the GeoArrow encoding (`ogr2ogr -f Parquet -lco GEOMETRY_ENCODING=GEOARROW`),
SuperDB reads it as nested arrays of `{x, y}` records: `{x, y}` for a point, `[{x, y}]` for a line or a
multipoint, `[[{x, y}]]` for a polygon or a multiline, `[[[{x, y}]]]` for a multipolygon.  `spatial.from_geoarrow`
turns such a value into a geometry (typed) of type `type` (the layer's type, which `ogr2ogr -nlt` fixes); null
stays null.

- `digits` rounds the coordinates to that many decimals: 7 (about 1 cm) matches GDAL's GeoJSONSeq in EPSG:4326
  and the 1e-7 degree grid of the predicates; -1 keeps every digit.
- `rewind` true orients the polygons as RFC 7946 (outer rings counter-clockwise, holes clockwise), as GeoJSONSeq
  does.  None of the operators of this extension needs it: it serves only to compare with a GeoJSONSeq export.

For a whole file, the operator [spatial.geoarrow_rows](../operators/geo_geoarrow.md) applies it to every row.

## Examples

---

With `rewind` true, the clockwise outer ring is reversed (RFC 7946):

```mdtest-input ga.sup
{code:"W",geometry:[[[{x:-71.3,y:46.8},{x:-71.3,y:46.9},{x:-71.2,y:46.9},{x:-71.2,y:46.8},{x:-71.3,y:46.8}]]]}
```

```mdtest-command dir=lib
super -s -c "import spatial
  SELECT code, spatial.from_geoarrow(geometry, 'MultiPolygon', 7, true) AS geometry
  FROM '$HOME/ga.sup'"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
{code:"W",geometry:{coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}::spatial.MultiPolygon}
```

The same five positions come back in the opposite order: only the winding changed.  The first ring of each
polygon is taken as the outer ring and the others as holes, as GeoArrow stores them; a ring of zero area is left
as it is, and the other types are not rewound.

## See also

- [spatial.geoarrow_rows](../operators/geo_geoarrow.md), [spatial.astext, spatial.asgeojson](st_output.md)
- [GDAL Parquet driver](https://gdal.org/drivers/vector/parquet.html), [GeoArrow](https://geoarrow.org)
