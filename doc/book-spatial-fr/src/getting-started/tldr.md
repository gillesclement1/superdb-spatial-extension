# En bref {#tldr}

Parcourez ces commandes d'une ligne pour saisir l'essentiel de ce que l'extension sait faire.  Elles
s'exécutent dans le dossier des fichiers de la bibliothèque (voir [Installation](install.md)),
et prennent la longitude puis la latitude, en degrés.  `-s` affiche les résultats en
texte ; sans cette option, `super` écrit son format binaire quand la sortie n'est pas un
terminal.  Les mots du domaine sont dans le [Glossaire](../glossary.md), et
les idées derrière chaque ligne, dans
[Le géospatial pour les développeurs SuperDB](../geospatial/intro.md).

## Mesurer un polygone, en mètres carrés sur l'ellipsoïde {#measure-a-polygon-in-square-metres-on-the-ellipsoid}
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```
## Mesurer la distance entre deux points, en mètres {#measure-the-distance-between-two-points-in-metres}
De Québec à Montréal, sur l'ellipsoïde :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_distance(st_point(-71.208, 46.814), st_point(-73.567, 45.509)))"
```
```mdtest-output
232875.
```
## Lire une FeatureCollection GeoJSON sous forme de lignes {#read-a-geojson-featurecollection-as-rows}
```
super -s -i json -c "unnest features | values {...properties, geometry}" layer.geojson
```
## Garder les entités d'une couche GeoJSON qui contiennent un point {#keep-the-features-of-a-geojson-layer-that-hold-a-point}
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "where st_intersects(geometry, st_point(-71.207, 46.812)) | values name" areas.json
```
## Calculer la superficie de chaque polygone d'une couche {#compute-the-area-of-every-polygon-of-a-layer}
```
super -I geo-types.spq -I geo.spq -s -c "values {pid:fid, geometry} | geo_area" layer.json
```
## Trouver un point à l'intérieur de chaque polygone, pour les étiquettes {#find-a-point-inside-each-polygon-for-labels}
```
super -I geo-types.spq -I geo.spq -s -c "values {pid:fid, geometry} | geo_point_on_surface" layer.json
```
## Préparer une couche de polygones une fois, puis y situer un million de points {#prepare-a-polygon-layer-once-then-locate-a-million-points-in-it}
Les tables `geo_bands` et `geo_boxes` doivent exister dans la base de données (voir
[geo_locate](../super-sql/operators/geo_locate.md)).
```
super db -I geo-rel.spq -c "from regions | values {layer:'regions', fid, geometry} | geo_prepare_locate"
super db -I geo-rel.spq -s -c "from pts | geo_locate 'regions' | count() by fid"
```
## Afficher des géométries en WKT {#print-geometries-as-wkt}
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_astext(geometry)" layer.json
```
## Lire un fichier GeoParquet écrit par GDAL {#read-a-geoparquet-file-written-by-gdal}
```
super -I geo-types.spq -I geoarrow.spq -s -c "geo_geoarrow_rows 'MultiPolygon', 7, false" layer.parquet
```
