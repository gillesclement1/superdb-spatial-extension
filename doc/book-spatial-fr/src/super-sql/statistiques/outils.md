# Lois de probabilité et outils {#distributions-and-helpers}

Les valeurs p des tests, et des points pour réaliser des tests.

Ces outils de référence servent aux autres pages et aux requêtes qui calculent leurs propres tests ; ils ne
constituent pas des étapes d'une analyse. Une valeur p est la probabilité, sous l'hypothèse nulle, d'obtenir un
résultat au moins aussi extrême. Selon ce qu'indique chaque page, elle porte sur une queue (fonction de répartition ou
probabilité de dépassement) ou sur deux (test bilatéral).

| Entrée | Genre | Questions traitées | R |
|---|---|---|---|
| [geo_norm_sf, geo_norm_cdf, geo_norm_p2, geo_chisq_sf, geo_chisq_cdf](../functions/geo_norm.md) | fonctions | la loi normale et la loi du khi-deux, pour les valeurs p | `pnorm`, `pchisq` |
| [st_geometricmedian, geo_square_grid, st_generatepoints](../functions/st_points.md) | fonctions, opérateur | un point médian, une grille carrée, des points aléatoires | (PostGIS : `ST_GeometricMedian`, `ST_SquareGrid`, `ST_GeneratePoints`) |
