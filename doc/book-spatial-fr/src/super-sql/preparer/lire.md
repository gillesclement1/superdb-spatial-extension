# Lire les données {#reading-data}

Faire entrer des géométries dans SuperDB sous une forme que le reste de l'extension lit :
des valeurs GeoJSON, ou leur forme typée, en longitude et latitude WGS 84 (voir [Types](../types.md) et
[Requêtes sur les géométries typées](../typed-geometries.md)).

Le format de fichier à charger, et les commandes `ogr2ogr` qui convertissent les autres, sont dans
[Formats de fichiers](formats.md).

**Sous `super db` seulement.** [geo_geocode](../operators/geo_geocode.md) lit des tables de la base de données (ses tables gc_*) : il s'exécute sous
`super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Ce qu'elle fait |
|---|---|---|
| [geo_geoarrow_rows](../operators/geo_geoarrow.md) | opérateur | lignes GeoParquet (géométries GeoArrow) vers GeoJSON |
| [geo_from_geoarrow](../functions/geo_from_geoarrow.md) | fonction | une géométrie GeoArrow vers GeoJSON |
| [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) | fonctions | entrée et sortie en texte |
| [Projections](../functions/st_transform.md) | fonctions | coordonnées d'un code EPSG vers un autre (les [projections prises en charge](../functions/st_transform.md#supported-projections), d'autres à venir) |
