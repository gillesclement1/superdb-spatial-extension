# Préparer et construire {#prepare-and-build}

La première moitié de l'extension produit des données : elle lit les couches, les vérifie et
les nettoie, prépare les tables qui rendent les jointures spatiales rapides, et construit de nouvelles
géométries (formes, superpositions, pavages). Ses résultats sont d'habitude conservés, en tables
de base de données ou en fichiers, puis interrogés maintes fois avec les entrées de
[Interroger](../interroger/intro.md).

Chaque entrée est marquée selon la façon de l'appeler :

- **opérateur** : un opérateur de flux, une étape du pipeline (`op`), pour le travail en masse sur des
  couches entières ;
- **fonction** : une fonction scalaire (`fn`), pour une valeur à la fois ;
- **plusieurs étapes** : une opération en plusieurs étapes, une suite de requêtes exécutées par un
  script pilote, pour des résultats qu'une seule requête SuperSQL ne sait pas encore calculer.

(Les cinq genres de briques sont présentés dans
l'[Introduction](../../intro.md#how-it-works).)

| Section | Ce qu'elle fait | PostGIS |
|---|---|---|
| [Lire les données](lire.md) | GeoParquet, formats texte, projections | `ST_GeomFromText`, `ST_Transform`, `shp2pgsql` |
| [Vérifier et nettoyer](verifier.md) | validité, simplification | `ST_IsValid`, `ST_Simplify` |
| [Préparer les couches](index-spatial.md) | l'index spatial de l'extension, sous forme de jeux de données préparés | `CREATE INDEX … USING GIST` |
| [Construire des géométries](construire.md) | de nouveaux points, lignes et polygones à partir d'autres | constructeurs, éditeurs, `ST_Centroid` |
| [Construire des polygones et des superpositions](../multi-step/intro.md) | anneaux à partir de segments, union, intersection, différence | `ST_Polygonize`, `ST_Union`, `ST_Intersection` |
| [Pavages](tessellations.md) | hexagones et cellules de grille : points par hexagone, cellules dans des polygones | `ST_HexagonGrid`, `ST_AsRaster` |
