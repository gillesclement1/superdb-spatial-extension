# spatial.asmvt, spatial.asflatgeobuf, spatial.fromflatgeobuf

*Operators*

vector tiles and FlatGeobuf files

## Synopsis

```
spatial.asmvt NAME, EXTENT, GEOM          input rows {GEOM, other fields}     output {mvt: bytes}
spatial.asflatgeobuf NAME, GEOM           input rows {GEOM, other fields}     output {fgb: bytes}
spatial.fromflatgeobuf FIELD              input rows {FIELD: bytes}           output a row per feature {fields, geometry}
```

Library: `geo-formats.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` and `st-extra.spq`).  `GEOM` and
`FIELD` are field names, as strings.  PostGIS equivalents: the aggregates `ST_AsMVT(row, name, extent, geom_name)` and
`ST_AsFlatGeobuf(row, false, geom_name)`, and `ST_FromFlatGeobuf`.  To write the bytes to a file: `values hex(mvt)`
gives the hex digits.

## spatial.asmvt

*Operator*

All the rows in one layer `NAME` of a Mapbox vector tile (specification 2.1): the geometry in `GEOM`, from
[spatial.asmvtgeom](../functions/st_binary.md#spatialasmvtgeom) (rows where it is `null` are left out); every other
top-level field is a property, string, float64, int64 or bool, `null` values left out.  A tile of several layers is
the concatenation of the bytes of each.  The tiles are not compressed.  Read back by GDAL: the same features,
properties and positions.

```mdtest-command dir=lib
super -s -c "import spatial values {name:'Québec', geom:spatial.asmvtgeom(spatial.point(-71.2, 46.8), spatial.tileenvelope(10, 309, 361), 4096, 256)} | spatial.asmvt 'places', 4096, 'geom'"
```
```mdtest-output
{mvt:0x1a2c78020a06706c61636573120c120200001801220409b81e021a046e616d6522090a075175c3a9626563288020}
```

Decoded, the tile holds one point feature with the property `name` « Québec », at (1948, 1) on the grid of 4096;
GDAL reads it back at about -71.19999, 46.80000.  Positions are snapped to that grid: at zoom 10 a unit is about
9.6 Web Mercator metres, so the tile keeps the position to that step, not to the precision of the input.

## spatial.asflatgeobuf

*Operator*

All the rows in one FlatGeobuf file (version 3), without spatial index: the geometry in `GEOM`, longitude and
latitude in EPSG:4326, in two dimensions; every other top-level field whose values are scalars is a column: int64
(Long), float64 (Double, also when int64 and float64 mix), bool, string, any other scalar written as its text; nested
records and arrays are left out.  Against GDAL, which reads it back, on 121 geometries of the seven types and
columns of the four kinds: the same geometries and values.

FlatBuffers are usually written from the end; here each table is written forward, its vtable first, then one
8-byte slot a field, then its children, every piece on 8 bytes.

## spatial.fromflatgeobuf

*Operator*

A row per feature of the FlatGeobuf file in `FIELD`: its columns as fields (`null` values left out), and `geometry`.
Every column type is read (byte to double, string, JSON and date-time as strings, binary as bytes); the spatial index,
if any, is skipped; positions have a third value when the file has Z.  The positions are read as written: the CRS of
the file is not checked and nothing is reprojected.  The features follow one another in the file, so finding them is
a walk: up to 1024 features a file and 64 properties a feature (for a bigger file, `ogr2ogr -f GeoJSONSeq` and read
the result).  Against GDAL on a file it wrote with a spatial index (120 features, eight columns), and on a 3D file:
the same features.

```mdtest-command dir=lib
super -s -c "import spatial values {name:'Québec', pop:549459, geometry:spatial.point(-71.2, 46.8)}, {name:'Lévis', pop:149683, geometry:spatial.point(-71.18, 46.75)} | spatial.asflatgeobuf 'places', 'geometry' | spatial.fromflatgeobuf 'fgb'"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{name:"Québec",pop:549459,geometry:{coordinates:[-71.2,46.8]}::spatial.Point}
{name:"Lévis",pop:149683,geometry:{coordinates:[-71.18,46.75]}::spatial.Point}
```

The round trip gives the rows back with the same values and types (`pop` stays int64, the accents survive): the
writer and the reader agree.  It does not show that other tools read the file the same way (the comparison with
GDAL above does), and what the writer leaves out is not restored: an altitude or a nested field is lost.

## See also

- [WKB, polylines, vector tiles](../functions/st_binary.md)
- PostGIS [ST_AsMVT](https://postgis.net/docs/ST_AsMVT.html), [ST_AsFlatGeobuf](https://postgis.net/docs/ST_AsFlatGeobuf.html),
  [ST_FromFlatGeobuf](https://postgis.net/docs/ST_FromFlatGeobuf.html)
