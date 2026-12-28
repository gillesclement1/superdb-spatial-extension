# Lire les données {#reading-data}

Ces entrées font entrer des géométries dans SuperDB sous une forme que le reste de l'extension sait lire : des
valeurs GeoJSON, ou leur forme typée, en longitude et en latitude WGS 84 (voir [Types](../types.md) et
[Requêtes sur les géométries typées](../typed-geometries.md)).

La page [Formats de fichiers](formats.md) indique le format de fichier à charger, et donne les commandes `ogr2ogr`
qui y convertissent les autres formats.

**Sous `super db` seulement.** [geo_geocode](../operators/geo_geocode.md) lit des tables de la base de données (ses tables gc_*). Il s'exécute
donc sous `super db` ; sous `super -c`, la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Ce qu'elle fait |
|---|---|---|
| [geo_geoarrow_rows](../operators/geo_geoarrow.md) | opérateur | convertit des lignes GeoParquet (géométries GeoArrow) en GeoJSON |
| [geo_from_geoarrow](../functions/geo_from_geoarrow.md) | fonction | convertit une géométrie GeoArrow en GeoJSON |
| [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) | fonctions | lit et écrit des géométries sous forme de texte |
| [Projections](../functions/st_transform.md) | fonctions | convertit des coordonnées d'un code EPSG à un autre (les [projections prises en charge](../functions/st_transform.md#supported-projections), d'autres à venir) |
