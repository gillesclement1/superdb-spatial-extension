# spatial.geoarrow_rows

*Operator*

GeoParquet input: GeoArrow geometries to GeoJSON

## Synopsis

```
spatial.geoarrow_rows <type>, <digits>, <rewind>
```
```
spatial.geoarrow_rows  input:  rows of a GeoParquet file written by GDAL with GeoArrow geometry
                   output: {...attributes, geometry: GeoJSON}   (GDAL's geometry_bbox column dropped)
```

Library: `geoarrow.spq` (with `geo-types.spq`, since 2.0).  PostGIS equivalent: none
(loading data, as `ogr2ogr -f PostgreSQL` or `shp2pgsql`).

## Description

SuperDB reads Parquet directly.  When GDAL writes the geometry in the GeoArrow encoding
(`ogr2ogr -f Parquet -lco GEOMETRY_ENCODING=GEOARROW`), SuperDB reads it as nested arrays of `{x, y}` records:
`{x, y}` for a point, `[{x, y}]` for a line or a multipoint, `[[{x, y}]]` for a polygon or a multiline,
`[[[{x, y}]]]` for a multipolygon.  `spatial.from_geoarrow` turns such a value into a geometry (typed) of type `type`
(the layer's type, which `ogr2ogr -nlt` fixes); null stays null.

- `digits` rounds the coordinates to that many decimals: 7 (about 1 cm) matches GDAL's GeoJSONSeq in EPSG:4326
  and the 1e-7 degree grid of the predicates; -1 keeps every digit.
- `rewind` true orients the polygons as RFC 7946 (outer rings counter-clockwise, holes clockwise), as GeoJSONSeq
  does.  GDAL does not orient GeoArrow polygons.  None of the operators of this extension needs it
  (`spatial.prepare_area` orients its edges itself, `spatial.validate` takes any winding, areas sum absolute values): it
  serves only to compare with a GeoJSONSeq export.

`spatial.geoarrow_rows <type>, <digits>, <rewind>` applies the function [spatial.from_geoarrow](../functions/geo_from_geoarrow.md) to the `geometry` column of every row and drops the
`geometry_bbox` column that GDAL adds.

A whole conversion takes two steps: GDAL writes the source, reprojected to EPSG:4326, to GeoParquet with GeoArrow
geometry, and SuperDB turns it into a BSUP file `{...attributes, geometry}`:

```
ogr2ogr -f Parquet -t_srs EPSG:4326 -nlt MULTIPOLYGON -lco GEOMETRY_ENCODING=GEOARROW regions.parquet regions.shp
super -o regions.bsup -c "import spatial spatial.geoarrow_rows 'MultiPolygon', 7, false" regions.parquet
```

With `digits` 7, the coordinates are those of GeoJSONSeq: with GDAL 3.13, 8,000 positions reprojected from EPSG:32198
were all equal to the Parquet values rounded to 7 decimals.

In the other direction, from SuperDB to GDAL, write GeoJSONSeq (`super -j`): the Parquet files SuperDB writes have
no `geo` metadata, so GDAL does not see their geometry.

## Examples

---

Two rows as SuperDB reads them from a GeoParquet file (written here in SUP, the text form of the same values):

```mdtest-input ga.sup
{code:"W",geometry:[[[{x:-71.3,y:46.8},{x:-71.3,y:46.9},{x:-71.2,y:46.9},{x:-71.2,y:46.8},{x:-71.3,y:46.8}]]],geometry_bbox:{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}}
{code:"E",geometry:[[[{x:-71.2000000123,y:46.8},{x:-71.1,y:46.8},{x:-71.1,y:46.9},{x:-71.2000000123,y:46.8}]]],geometry_bbox:{xmin:-71.2,ymin:46.8,xmax:-71.1,ymax:46.9}}
```

```mdtest-command dir=lib
super -s -c "import spatial spatial.geoarrow_rows 'MultiPolygon', 7, false" ~/ga.sup
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
{code:"W",geometry:{coordinates:[[[[-71.3,46.8],[-71.3,46.9],[-71.2,46.9],[-71.2,46.8],[-71.3,46.8]]]]}::spatial.MultiPolygon}
{code:"E",geometry:{coordinates:[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}::spatial.MultiPolygon}
```

In row E, -71.2000000123 comes out as -71.2: 7 decimals put it on the 1e-7 degree grid, on the vertex of W, and
`geometry_bbox` is gone.  With `rewind` false, the rings keep GDAL's order (the ring of W is clockwise).  The type
is not read from the data: a type nested less deeply than the column leaves error values in the coordinates, and
two types of the same depth (`Polygon` and `MultiLineString`) are not told apart.

## See also

- [GDAL Parquet driver](https://gdal.org/drivers/vector/parquet.html), [GeoArrow](https://geoarrow.org)
- [spatial.from_geoarrow](../functions/geo_from_geoarrow.md), [geo_utilities](geo_utilities.md), [spatial.astext, spatial.asgeojson](../functions/st_output.md)
