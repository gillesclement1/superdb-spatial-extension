# Reading Data

Getting geometries into SuperDB in a shape the rest of the extension reads:
GeoJSON values in WGS 84 longitude and latitude (see [Types](../types.md)).

| Entry | Kind | What it does |
|---|---|---|
| [geo_geoarrow_rows](../operators/geo_geoarrow.md) | operator | GeoParquet rows (GeoArrow geometries) to GeoJSON |
| [geo_from_geoarrow](../functions/geo_from_geoarrow.md) | function | one GeoArrow geometry to GeoJSON |
| [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) | functions | text input and output |
| [Projections](../functions/st_transform.md) | functions | coordinates from one EPSG code to another (the [supported projections](../functions/st_transform.md#supported-projections), more to come) |
