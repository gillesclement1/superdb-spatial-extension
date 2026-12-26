# File Formats

Which file format to use to bring a layer into SuperDB and to take it out, and what becomes of the other formats.

In short:
- **GeoJSONSeq is the recommended exchange format**: one GeoJSON feature per line, read and written by SuperDB as
  plain JSON.
- **GDAL's `ogr2ogr` converts the rest** (Shapefile, GeoPackage, KML, FlatGeobuf, GML, File Geodatabase, …) to and
  from GeoJSONSeq.
- **WKT and WKB are kept**, for exchange with databases and other tools, one geometry at a time.
- **KML, GML, MVT, encoded polylines and geohash are supported for compatibility, not optimized.**
- **No function is removed.**

## GeoJSONSeq

GeoJSONSeq ([RFC 8142](https://www.rfc-editor.org/rfc/rfc8142)) is a sequence of GeoJSON
([RFC 7946](https://www.rfc-editor.org/rfc/rfc7946)) features, one per line, in WGS 84 longitude and latitude:

```
{"type":"Feature","properties":{"name":"A","n":1},"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"type":"Feature","properties":{"name":"B","n":2},"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]]}}
```

It is the recommended exchange format because it is already the extension's own form:
- **No parser in SuperSQL.**  Each line is read by SuperDB's JSON reader, and its geometry is a GeoJSON value that
  every function of the extension takes as it is (see [Types](../types.md)).  The text formats below are parsed by
  functions written in SuperSQL, row by row.
- **A stream.**  One feature per line: a file can be cut, concatenated, filtered with line tools and read in one
  pass, without a closing bracket to wait for (unlike a `FeatureCollection`).
- **The coordinate system is fixed.**  RFC 7946 allows only WGS 84 longitude and latitude, which is what the
  extension expects.
- **GDAL reads and writes it**, so every format GDAL knows is one `ogr2ogr` command away.

Read a GeoJSONSeq file, keep its properties as fields, and store the layer in BSUP:

```sh
super -i json -o layer.bsup -c "values {...properties, geometry}" layer.geojsonl
```

With the library, the same load can type the geometries (see [Queries on Typed Geometries](../typed-geometries.md))
and store their bounding boxes (see [The Stored Bounding Box](../functions/st_bbox.md#the-stored-bounding-box)):

```sh
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -i json -o layer.bsup \
  -c "values {...properties, geometry:st_addbbox(geo_typed(geometry))}" layer.geojsonl
```

Write a layer back as GeoJSONSeq with `-j` (line-oriented JSON).  A typed geometry has no `type` member, so turn it
back into GeoJSON first with [geo_untyped](../functions/geo_types.md):

```sh
super -I geo-types.spq -j \
  -c "from layer.bsup | values {type:'Feature', properties:{name, n}, geometry:geo_untyped(geometry)}" > out.geojsonl
```

Write it without a record separator: GDAL's default (`-lco RS=NO`) gives one JSON value per line, which SuperDB
reads; a file written with `-lco RS=YES` starts each line with the character `0x1E`, which is not JSON.

## Recipes with ogr2ogr

[GDAL](https://gdal.org)'s `ogr2ogr` converts between GeoJSONSeq and the other formats.  When it writes GeoJSONSeq,
it reprojects to WGS 84 longitude and latitude and writes 7 decimals (about 1 cm, the grid of the predicates); both
are its defaults (`-lco COORDINATE_PRECISION=7`), checked with GDAL 3.13.

Into GeoJSONSeq:

| From | Command |
|---|---|
| Shapefile | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.shp` |
| GeoPackage, one layer | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gpkg LAYER` |
| GeoPackage, some fields and rows | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gpkg LAYER -select name,code -where "code > 100"` |
| KML | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.kml` |
| FlatGeobuf | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.fgb` |
| GML | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.gml` |
| File Geodatabase | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gdb LAYER` |
| GeoParquet | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.parquet` (or read it directly, below) |
| Esri JSON (a server's `f=json`) | `ogr2ogr -f GeoJSONSeq layer.geojsonl ESRIJSON:layer.json` |

`ogrinfo data.gpkg` lists the layers of a file that has several.  Some formats add fields of their own: KML gives
`id`, `tessellate`, `extrude` and `visibility` (and its `name` becomes `Name`), GML a `gml_id`; keep the fields
wanted with `-select`.  A projected source (EPSG:32198, a UTM zone, …) needs nothing more: GeoJSONSeq is always
written in longitude and latitude.

Out of GeoJSONSeq:

| To | Command |
|---|---|
| GeoPackage | `ogr2ogr -f GPKG data.gpkg out.geojsonl -nln LAYER` |
| Shapefile | `ogr2ogr -f "ESRI Shapefile" layer.shp out.geojsonl -nlt PROMOTE_TO_MULTI` |
| FlatGeobuf | `ogr2ogr -f FlatGeobuf layer.fgb out.geojsonl` |
| KML | `ogr2ogr -f KML layer.kml out.geojsonl` |
| A projected system | add `-t_srs EPSG:32198` (or the code wanted) to any of these |

A Shapefile holds one kind of geometry: a layer that mixes points and lines must be split first (`-where`, or one
query per kind with [geo_kind](../functions/geo_types.md)).  `-nlt PROMOTE_TO_MULTI` lets polygons and
multipolygons share one file.

## WKT and WKB

WKT and WKB are kept: they are how databases and many tools exchange one geometry at a time, in a text or a bytes
column.

| Format | In | Out |
|---|---|---|
| WKT, EWKT | [st_geomfromtext, st_geomfromewkt](../functions/st_formats.md#st_geomfromtext) | [st_astext](../functions/st_output.md#st_astext), [st_asewkt](../functions/st_formats.md#st_asewkt) |
| WKB, EWKB | [st_geomfromwkb, st_geomfromewkb](../functions/st_binary.md#st_geomfromwkb-st_geomfromewkb) | [st_asbinary, st_asewkb, st_ashexewkb](../functions/st_binary.md#st_asbinary-st_asewkb-st_ashexewkb) |

For a whole layer, prefer GeoJSONSeq: the WKT and WKB readers parse in SuperSQL and are well behind the native
readers of DuckDB and PostGIS (see [Reading Formats](../../benchmarks.md#reading-formats) in Benchmarks).  Read a
layer once and store it in BSUP; the later queries never parse the text again.

## Supported for Compatibility, Not Optimized

These formats work, with examples checked on their pages, but no effort goes into their speed: use them where a tool or a protocol asks
for them, not to store or move a layer.

| Format | Functions | Note |
|---|---|---|
| KML | [st_askml](../functions/st_formats.md#st_askml) | output only; read KML with `ogr2ogr` |
| GML | [st_asgml](../functions/st_formats.md#st_asgml) | output only; read GML with `ogr2ogr` |
| Mapbox vector tiles (MVT) | [st_tileenvelope, st_asmvtgeom](../functions/st_binary.md#st_tileenvelope), [geo_asmvt](../operators/geo_formats.md#geo_asmvt) | tiles not compressed |
| Encoded polylines | [st_asencodedpolyline, st_linefromencodedpolyline](../functions/st_binary.md#st_asencodedpolyline-st_linefromencodedpolyline) | |
| Geohash | [st_geohash, st_pointfromgeohash](../functions/st_formats.md#st_geohash) | also a sort key (see [Spatial Indexing the ADM Way](../../spatial-indexing.md#a-layer-sorted-by-a-spatial-key)) |

## The Other Readers and Writers

Nothing is removed.  [st_assvg](../functions/st_formats.md#st_assvg) draws a geometry as an SVG path;
[geo_asflatgeobuf and geo_fromflatgeobuf](../operators/geo_formats.md) write and read FlatGeobuf in SuperSQL; and
[geo_geoarrow_rows](../operators/geo_geoarrow.md) reads GeoParquet written by GDAL with GeoArrow geometries, through
SuperDB's own Parquet reader.  For FlatGeobuf files, the `ogr2ogr` recipes above are the simpler road.

## Speed of the Formats

The speed of each function above, on input and on output, is in [Reading Formats](../../benchmarks.md#reading-formats)
and [Writing Formats](../../benchmarks.md#writing-formats): for example, 13 340 multipolygons take 6.5 s in WKT with
`st_geomfromtext`, and 0.53 s in GeoParquet with `geo_geoarrow_rows`.  Loading a whole file in each format (GeoJSONSeq
against Shapefile, GeoPackage, FlatGeobuf and GeoParquet, conversion included) has not been measured yet: a short
benchmark of the formats will come later, and this page will give its figures then.
