# Construire des géométries {#building-geometries}

Les fonctions et l'opérateur présentés ici construisent de nouvelles géométries à partir de géométries existantes :
une valeur à la fois, ou une géométrie par polygone d'une couche.

| Entrée | Genre | Rôle |
|---|---|---|
| [Constructeurs](../functions/st_constructors.md) | fonctions | points, lignes, polygones, enveloppes, et fonctions relatives au SRID |
| [Éditeurs](../functions/st_editors.md) | fonctions | modifier les sommets d'une géométrie |
| [Affinités, grille et découpage](../functions/st_affine.md) | fonctions | déplacer, mettre à l'échelle, faire pivoter, aligner sur une grille, découper selon un rectangle |
| [Outils pour les polygones](../functions/geo_geometry.md) | fonctions | convertir un polygone en multipolygone, calculer son rectangle englobant |
| [Collections et emprise](../functions/st_collections.md) | fonctions | construire des polygones à partir de lignes, des collections, et calculer l'emprise |
| [Centroïde](../functions/st_centroid.md) | fonctions | le centre de masse d'une géométrie |
| [spatial.point_on_surface](../operators/geo_point_on_surface.md) | opérateur | pour chaque polygone, un point dont la situation à l'intérieur du polygone est garantie |
