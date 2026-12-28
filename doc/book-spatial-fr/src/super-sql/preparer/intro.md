# Préparer et construire {#prepare-and-build}

La première moitié de l'extension produit des données. Elle lit les couches, les vérifie et les nettoie, prépare les
tables qui accélèrent les jointures spatiales, et construit de nouvelles géométries (formes, superpositions spatiales,
pavages). Ses résultats sont habituellement conservés, dans des tables d'une base de données ou dans des fichiers,
puis interrogés autant de fois que nécessaire au moyen des entrées de la partie [Interroger](../interroger/intro.md).

Chaque entrée porte une mention qui précise son mode d'appel :

- **opérateur** : un opérateur de flux, qui constitue une étape d'un pipeline de traitement (`op`), pour traiter en
  bloc des couches entières ;
- **fonction** : une fonction scalaire (`fn`), pour une valeur à la fois ;
- **plusieurs étapes** : une opération en plusieurs étapes, c'est-à-dire une suite de requêtes qu'exécute un script
  de pilotage, pour les résultats qu'une requête SuperSQL unique ne permet pas encore de calculer.

L'[Introduction](../../intro.md#how-it-works) présente les cinq composants fondamentaux.

| Section | Contenu | PostGIS |
|---|---|---|
| [Lire les données](lire.md) | GeoParquet, formats textuels, projections | `ST_GeomFromText`, `ST_Transform`, `shp2pgsql` |
| [Vérifier et nettoyer](verifier.md) | validité, simplification | `ST_IsValid`, `ST_Simplify` |
| [Préparer les couches](index-spatial.md) | index spatial de l'extension, sous forme de jeux de données préparés | `CREATE INDEX … USING GIST` |
| [Construire des géométries](construire.md) | nouveaux points, lignes et polygones, construits à partir de géométries existantes | constructeurs, éditeurs, `ST_Centroid` |
| [Construire des polygones et des superpositions](../multi-step/intro.md) | anneaux construits à partir de segments ; union, intersection, différence | `ST_Polygonize`, `ST_Union`, `ST_Intersection` |
| [Pavages](tessellations.md) | hexagones et cellules de grille : dénombrement des points par hexagone, cellules contenues dans des polygones | `ST_HexagonGrid`, `ST_AsRaster` |
