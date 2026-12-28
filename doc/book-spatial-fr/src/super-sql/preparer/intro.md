# Préparer et construire {#prepare-and-build}

La première moitié de l'extension produit des données. Elle lit les couches, les vérifie et les nettoie, prépare les
tables qui accélèrent les jointures spatiales, et construit de nouvelles géométries (formes, superpositions, pavages).
On conserve d'habitude ses résultats, dans des tables de base de données ou dans des fichiers, puis on les interroge à
volonté avec les entrées de la partie [Interroger](../interroger/intro.md).

Chaque entrée porte une mention qui indique comment l'appeler :

- **opérateur** : un opérateur de flux, qui forme une étape du pipeline (`op`), pour traiter en masse des couches
  entières ;
- **fonction** : une fonction scalaire (`fn`), pour une valeur à la fois ;
- **plusieurs étapes** : une opération en plusieurs étapes, c'est-à-dire une suite de requêtes qu'exécute un script
  pilote, pour les résultats qu'une seule requête SuperSQL ne sait pas encore calculer.

L'[Introduction](../../intro.md#how-it-works) présente les cinq genres de briques.

| Section | Ce qu'elle fait | PostGIS |
|---|---|---|
| [Lire les données](lire.md) | GeoParquet, formats textuels, projections | `ST_GeomFromText`, `ST_Transform`, `shp2pgsql` |
| [Vérifier et nettoyer](verifier.md) | la validité, la simplification | `ST_IsValid`, `ST_Simplify` |
| [Préparer les couches](index-spatial.md) | l'index spatial de l'extension, sous forme de jeux de données préparés | `CREATE INDEX … USING GIST` |
| [Construire des géométries](construire.md) | de nouveaux points, lignes et polygones, construits à partir d'autres géométries | constructeurs, éditeurs, `ST_Centroid` |
| [Construire des polygones et des superpositions](../multi-step/intro.md) | des anneaux à partir de segments ; l'union, l'intersection, la différence | `ST_Polygonize`, `ST_Union`, `ST_Intersection` |
| [Pavages](tessellations.md) | hexagones et cellules de grille : les points par hexagone, les cellules dans des polygones | `ST_HexagonGrid`, `ST_AsRaster` |
