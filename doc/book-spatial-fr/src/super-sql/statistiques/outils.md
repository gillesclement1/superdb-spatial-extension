# Lois de probabilité et outils {#distributions-and-helpers}

Les valeurs p des tests, et des points pour faire des tests.

Ce sont des outils de référence, employés par les autres pages et par les requêtes qui calculent leurs propres tests ;
ce ne sont pas des étapes d'une analyse. Une valeur p est la probabilité, sous l'hypothèse nulle, d'un résultat au
moins aussi extrême : une queue (fonction de répartition ou probabilité de dépassement) ou deux (bilatérale), selon ce
que dit chaque page.

| Entrée | Genre | À quoi elle répond | R |
|---|---|---|---|
| [geo_norm_sf, geo_norm_cdf, geo_norm_p2, geo_chisq_sf, geo_chisq_cdf](../functions/geo_norm.md) | fonctions | la loi normale et la loi du khi-deux, pour les valeurs p | `pnorm`, `pchisq` |
| [st_geometricmedian, geo_square_grid, st_generatepoints](../functions/st_points.md) | fonctions, opérateur | point médian, grille carrée, points aléatoires | (PostGIS : `ST_GeometricMedian`, `ST_SquareGrid`, `ST_GeneratePoints`) |
