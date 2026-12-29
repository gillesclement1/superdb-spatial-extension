# TL;DR

Skim these one liners to get the gist of what the extension can do.  They
run in the directory of the library files (see [Installation](install.md)),
and take longitude then latitude, in degrees.  `-s` prints the results as
text; without it, `super` writes its binary format when the output is not a
terminal.  The words of the field are in the [Glossary](../glossary.md), and
the ideas behind each line in
[Geospatial for SuperDB Developers](../geospatial/intro.md).

## Measure a polygon, in square metres on the ellipsoid
```mdtest-command dir=lib
super -s -c "import spatial values round(spatial.area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```
## Measure the distance between two points, in metres
Québec City to Montréal, on the ellipsoid:
```mdtest-command dir=lib
super -s -c "import spatial values round(spatial.distance(spatial.point(-71.208, 46.814), spatial.point(-73.567, 45.509)))"
```
```mdtest-output
232875.
```
## Read a GeoJSON FeatureCollection as rows
```
super -s -i json -c "unnest features | values {...properties, geometry}" layer.geojson
```
## Keep the features of a GeoJSON layer that hold a point
```
super -s -c "import spatial where spatial.intersects(geometry, spatial.point(-71.207, 46.812)) | values name" areas.json
```
## Compute the area of every polygon of a layer
```
super -s -c "import spatial values {pid:fid, geometry} | spatial.areas" layer.json
```
## Find a point inside each polygon, for labels
```
super -s -c "import spatial values {pid:fid, geometry} | spatial.point_on_surface" layer.json
```
## Prepare a polygon layer once, then locate a million points in it
The tables `geo_bands` and `geo_boxes` must exist in the database (see
[spatial.locate](../super-sql/operators/geo_locate.md)).
```
super db -c "import spatial from regions | values {layer:'regions', fid, geometry} | spatial.prepare_locate"
super db -s -c "import spatial from pts | spatial.locate 'regions' | count() by fid"
```
## Print geometries as WKT
```
super -s -c "import spatial values spatial.astext(geometry)" layer.json
```
## Read a GeoParquet file written by GDAL
```
super -s -c "import spatial spatial.geoarrow_rows 'MultiPolygon', 7, false" layer.parquet
```
