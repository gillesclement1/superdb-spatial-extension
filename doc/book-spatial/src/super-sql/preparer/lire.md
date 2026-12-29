# Reading Data

Getting geometries into SuperDB in a shape the rest of the extension reads:
GeoJSON values, or their typed form, in WGS 84 longitude and latitude (see [Types](../types.md) and
[Queries on Typed Geometries](../typed-geometries.md)).

Which file format to load, and the `ogr2ogr` commands that convert the others, are in
[File Formats](formats.md).

**Under `super db` only.**  [spatial.geocode](../operators/geo_geocode.md) reads tables of the database (its tables gc_*): it runs under
`super db`, and under `super -c` the query stops with an error (see
[Queries on Files, Queries on a Database](../queries.md#queries-on-files-queries-on-a-database)).

| Entry | Kind | What it does |
|---|---|---|
| [spatial.geoarrow_rows](../operators/geo_geoarrow.md) | operator | GeoParquet rows (GeoArrow geometries) to GeoJSON |
| [spatial.from_geoarrow](../functions/geo_from_geoarrow.md) | function | one GeoArrow geometry to GeoJSON |
| [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) | functions | text input and output |
| [Projections](../functions/st_transform.md) | functions | coordinates from one EPSG code to another (the [supported projections](../functions/st_transform.md#supported-projections), more to come) |
