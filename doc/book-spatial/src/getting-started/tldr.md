# TL;DR

Skim these one liners to get the gist of what the extension can do.  They
run in the directory of the library files (see [Installation](install.md)).

## Measure a polygon, in square metres on the ellipsoid
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -c "values st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9))"
```
## Measure the distance between two points, in metres
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -c "values st_distance(st_point(-71.208, 46.814), st_point(-73.567, 45.509))"
```
## Keep the features of a GeoJSON layer that hold a point
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -c "where st_intersects(geometry, st_point(-71.207, 46.812)) | values name" areas.json
```
## Compute the area of every polygon of a layer
```
super -I geo-types.spq -I geo.spq -c "values {pid:fid, geometry} | geo_area" layer.json
```
## Find a point inside each polygon, for labels
```
super -I geo-types.spq -I geo.spq -c "values {pid:fid, geometry} | geo_point_on_surface" layer.json
```
## Prepare a polygon layer once, then locate a million points in it
The tables `geo_bands` and `geo_boxes` must exist in the database (see
[geo_locate](../super-sql/operators/geo_locate.md)).
```
super db -I geo-rel.spq -c "from regions | values {layer:'regions', fid, geometry} | geo_prepare_locate"
super db -I geo-rel.spq -c "from pts | geo_locate 'regions' | count() by fid"
```
## Print geometries as WKT
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -c "values st_astext(geometry)" layer.json
```
## Read a GeoParquet file written by GDAL
```
super -I geo-types.spq -I geoarrow.spq -c "geo_geoarrow_rows 'MultiPolygon', 7, false" layer.parquet
```
