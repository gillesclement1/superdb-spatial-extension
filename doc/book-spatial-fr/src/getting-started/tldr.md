# En bref {#tldr}

Les commandes suivantes, d'une ligne chacune, présentent l'essentiel des fonctionnalités de l'extension spatiale pour
SuperDB. Exécutez-les dans le dossier des fichiers de la bibliothèque (voir [Installation](install.md)). Les coordonnées
s'écrivent en degrés, la longitude d'abord, puis la latitude. L'option `-s` affiche les résultats en texte ; sans elle,
`super` écrit son format binaire dès que la sortie n'est pas un terminal. Le [Glossaire](../glossary.md) définit les
termes du domaine, et [Les données géospatiales pour les développeurs SuperDB](../geospatial/intro.md) présente les
notions sur lesquelles reposent ces commandes.

## Mesurer la superficie d'un polygone, en mètres carrés sur l'ellipsoïde {#measure-a-polygon-in-square-metres-on-the-ellipsoid}
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```
## Mesurer la distance entre deux points, en mètres {#measure-the-distance-between-two-points-in-metres}
De Québec à Montréal, mesurée sur l'ellipsoïde :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_distance(st_point(-71.208, 46.814), st_point(-73.567, 45.509)))"
```
```mdtest-output
232875.
```
## Lire une FeatureCollection GeoJSON, une entité géographique par ligne {#read-a-geojson-featurecollection-as-rows}
```
super -s -i json -c "unnest features | values {...properties, geometry}" layer.geojson
```
## Sélectionner les entités d'une couche GeoJSON qui contiennent un point {#keep-the-features-of-a-geojson-layer-that-hold-a-point}
```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "where st_intersects(geometry, st_point(-71.207, 46.812)) | values name" areas.json
```
## Calculer la superficie de chaque polygone d'une couche {#compute-the-area-of-every-polygon-of-a-layer}
```
super -I geo-types.spq -I geo.spq -s -c "values {pid:fid, geometry} | geo_area" layer.json
```
## Trouver un point à l'intérieur de chaque polygone, pour le placement des étiquettes {#find-a-point-inside-each-polygon-for-labels}
```
super -I geo-types.spq -I geo.spq -s -c "values {pid:fid, geometry} | geo_point_on_surface" layer.json
```
## Préparer une couche de polygones une seule fois, puis y situer un million de points {#prepare-a-polygon-layer-once-then-locate-a-million-points-in-it}
La base de données doit déjà contenir les tables `geo_bands` et `geo_boxes` (voir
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
