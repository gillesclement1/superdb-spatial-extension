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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```
## Measure the distance between two points, in metres
Québec City to Montréal, on the ellipsoid:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_distance(st_point(-71.208, 46.814), st_point(-73.567, 45.509)))"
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "where st_intersects(geometry, st_point(-71.207, 46.812)) | values name" areas.json
```
## Compute the area of every polygon of a layer
```
super -I geo-types.spq -I geo.spq -s -c "values {pid:fid, geometry} | geo_area" layer.json
```
## Find a point inside each polygon, for labels
```
super -I geo-types.spq -I geo.spq -s -c "values {pid:fid, geometry} | geo_point_on_surface" layer.json
```
## Prepare a polygon layer once, then locate a million points in it
The tables `geo_bands` and `geo_boxes` must exist in the database (see
[geo_locate](../super-sql/operators/geo_locate.md)).
```
super db -I geo-rel.spq -c "from regions | values {layer:'regions', fid, geometry} | geo_prepare_locate"
super db -I geo-rel.spq -s -c "from pts | geo_locate 'regions' | count() by fid"
```
## Print geometries as WKT
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_astext(geometry)" layer.json
```
## Read a GeoParquet file written by GDAL
```
super -I geo-types.spq -I geoarrow.spq -s -c "geo_geoarrow_rows 'MultiPolygon', 7, false" layer.parquet
```
