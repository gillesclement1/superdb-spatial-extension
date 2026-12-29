# Lire les données {#reading-data}

Les entrées de cette section chargent des géométries dans SuperDB sous une forme que le reste de l'extension peut
traiter : des valeurs GeoJSON, ou leur forme typée, en longitude et en latitude WGS 84 (voir [Types](../types.md) et
[Requêtes sur les géométries typées](../typed-geometries.md)).

La page [Formats de fichiers](formats.md) indique le format de fichier recommandé pour le chargement et donne les
commandes `ogr2ogr` qui permettent d'y convertir les autres formats.

**Sous `super db` seulement.** [spatial.geocode](../operators/geo_geocode.md) lit des tables de la base de données (ses
tables gc_*). Il s'exécute donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Rôle |
|---|---|---|
| [spatial.geoarrow_rows](../operators/geo_geoarrow.md) | opérateur | convertit des lignes GeoParquet (géométries GeoArrow) en GeoJSON |
| [spatial.from_geoarrow](../functions/geo_from_geoarrow.md) | fonction | convertit une géométrie GeoArrow en GeoJSON |
| [WKT, SVG, KML, GML, Geohash](../functions/st_formats.md) | fonctions | lisent et écrivent des géométries sous forme textuelle |
| [Projections](../functions/st_transform.md) | fonctions | convertissent des coordonnées d'un code EPSG à un autre (voir les [projections prises en charge](../functions/st_transform.md#supported-projections); d'autres sont envisagées) |
