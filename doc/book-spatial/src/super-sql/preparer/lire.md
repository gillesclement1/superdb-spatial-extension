# Reading Data

Getting geometries into SuperDB in a shape the rest of the extension reads:
GeoJSON values, or their typed form, in WGS 84 longitude and latitude (see [Types](../types.md) and
[Queries on Typed Geometries](../typed-geometries.md)).

Which file format to load, and the `ogr2ogr` commands that convert the others, are in
[File Formats](formats.md).

**Under `super db` only, on the branch `main`.**  [geo_geocode](../operators/geo_geocode.md) reads tables of the database (its tables gc_*), always
on its branch `main` (`from <table>@main`).  They run only under `super db`; under `super -c` the query stops
before it reads anything, and the first line of the error is

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
current directory instead, and reread it once per input row: wrong results ([Changes](../../changes.md)).

| Entry | Kind | What it does |
|---|---|---|
| [geo_geoarrow_rows](../operators/geo_geoarrow.md) | operator | GeoParquet rows (GeoArrow geometries) to GeoJSON |
| [geo_from_geoarrow](../functions/geo_from_geoarrow.md) | function | one GeoArrow geometry to GeoJSON |
| [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) | functions | text input and output |
| [Projections](../functions/st_transform.md) | functions | coordinates from one EPSG code to another (the [supported projections](../functions/st_transform.md#supported-projections), more to come) |
