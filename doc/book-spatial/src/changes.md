# Changes

## Tables read on the branch main, under super db only

**What was wrong, and when.**  68 operators read tables of the database, directly or through another operator:
the weights of the spatial statistics (geo_weights), the points of geo_prepare_knn (geo_knn_points,
geo_knn_counts), the tables of geo_prepare (geo_cells, geo_bands, geo_boxes, geo_rings, geo_edges, geo_contacts),
and those of geo_intersection_area, geo_de9im, geo_validate, geo_simplify, geo_build, geo_overlay and geo_geocode.
Under `super db`, where these names are tables, every result was right, and the examples of this book are
unchanged.  Under `super -c`, a name is a file of the current directory: when files of these names existed (tables
exported, say), SuperDB reread the file once per input row wherever the read follows the input (in the body of an
operator, in a branch of fork, on the right of a join), and the results were wrong, without an error: 24 of the
book's 47 queries that call these operators, rerun under `super -c` on the tables exported to files, gave wrong
numbers (Moran's I with each pair of weights counted once per district, densities of geo_kde 450 times too large,
relations and areas wrong).  Without such files, `super -c` stopped with "file does not exist".

**Now.**  Every read of a table in the library is `from <table>@main`: under `super db`, the same rows (the branch
`main`, the one `load` writes to unless `-use` names another); under `super -c`, the query stops before it reads
anything, with this error, for geo_moran for one:

```
unknown argument "commit" in geo-stats.spq at line 280, column 30:
```

The introduction of each family concerned says so.  `validation/join/check.sh` checks that every read of a table is
pinned to `main`, that each of the 68 operators is refused under `super -c` and compiles under `super db`, and that
each of the 47 queries of the book is refused under `super -c` (before: all of them ran or failed otherwise).

## Spatial statistics, lot 2

New operators, each checked against R: [geo_moran_mc, geo_lisa_perm](super-sql/operators/geo_moran_mc.md) (spdep),
[geo_kest](super-sql/operators/geo_kest.md) and [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md)
(spatstat), [geo_geary](super-sql/operators/geo_geary.md), [geo_joincount](super-sql/operators/geo_joincount.md)
and [geo_lee](super-sql/operators/geo_lee.md) (spdep), [geo_idw, geo_idw_points](super-sql/operators/geo_idw.md) and
[geo_variogram, geo_variogram_fit](super-sql/operators/geo_variogram.md) (gstat),
[geo_gwss](super-sql/operators/geo_gwss.md) and [geo_gwr, geo_gwr_bw](super-sql/operators/geo_gwr.md) (GWmodel),
[geo_emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md) (sfdep), and the chi-squared distribution
([geo_chisq_sf, geo_chisq_cdf](super-sql/functions/geo_norm.md#the-chi-squared-distribution)).

**Planar operators: metres only.**  The operators that project the points to an EPSG
([geo_kest](super-sql/operators/geo_kest.md), [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md),
[geo_variogram](super-sql/operators/geo_variogram.md) and [geo_idw_points](super-sql/operators/geo_idw.md)) take a
projection in metres, such as Quebec Lambert (32198), MTM or UTM; an EPSG in degrees (4326, 4269, 4617) is refused
with one error, and so is Web Mercator (3857): its scale is 1 / cos(latitude), its areas 2.1 times too large in
Quebec.

**Emerging hot spots: ArcGIS's rules.**  geo_emerging_hotspots classes the places by ArcGIS Pro's definitions;
geo_emerging_hotspots_rules with `"sfdep"` keeps sfdep's rules, quirks included, to compare with R (a weakening
cold spot is an intensifying hot spot there).

**Non-finite values refused.**  A value +Inf or -Inf, or beyond ±1e150 where it enters sums of squares (a square
overflows float64), is given back as an error and left out, as NaN already was; a statistic that is not a finite
number gives an error, never a rank or a p-value.  Weights that sum to 0 (S0 = 0) are refused by geo_moran_mc and
geo_geary; in geo_lisa_perm, a unit whose weights are all 0 is an island (p_sim null).  No output of geo_moran,
geo_lisa, geo_gi, geo_gi_star, geo_geary, geo_joincount or geo_lee holds a NaN or an infinite number: such a
statistic (subnormal weights, for one) is one error.  Weights so small that their squares are subnormal (a sum of
squares below 2.2e-308, from weights below about 1.5e-154) are refused: by geo_moran and geo_geary as one error
(S1), by geo_lisa, geo_lisa_perm and geo_gi for each unit concerned (they gave a variance 0, or a z from a few
digits, without an error); geo_gi_star, which adds the weight 1 of the unit itself, is computed.  The values are brought near 1 by a power of 2 before their
squares and fourth powers are summed: the statistics, which do not depend on the scale, are the same to the bit,
and values near 1e80 or 1e-200 no longer overflow or underflow (geo_lee gave L = 0 from about 1e78, geo_moran and
geo_geary a variance NaN at 1e80).

**Published operators of lot 1 that now refuse +Inf and -Inf**, as they refused NaN: [geo_moran, geo_lisa,
geo_gi and geo_gi_star](super-sql/operators/geo_moran.md) (and the values beyond ±1e150), and, through `_gp_xy` and
`_gp_num`, [geo_mean_center](super-sql/operators/geo_centrography.md) and the other centrographic operators, and the
KDE ([geo_kde, geo_kde_sum, geo_kde_bandwidth](super-sql/operators/geo_kde.md)), for their coordinates, weights and
parameters.  The row at fault is an error, and the others are computed.  For one, geo_gi_star on 1, 2, 4, 3, 6, +Inf
over a chain gave, on every row, `e_g:NaN` and `var_g:NaN` (and `g:NaN` on two), with null z and p; it now gives an
error for the sixth row and, for the five others, their statistics computed without it.

**Fixed in lot 1.**  [geo_weights_row](super-sql/operators/geo_weights.md) gave w 0 for integer weights (an integer
division); it now gives w / (sum of the row) as a float.

**Results reproducible to the last bit.**  The statistics of lot 1 ([geo_moran, geo_lisa, geo_gi,
geo_gi_star](super-sql/operators/geo_moran.md)) and of lot 2 could change in their last digit from one run to the
next on the same data: a floating-point sum depends on its order, and the order of a join's output and the
batching of the rows change between runs (the engine's sum also depends on the batching).  geo_geary and geo_lee
gave two or three different outputs in 30 runs on the 1,281 municipalities of Quebec.  The extension now sorts
before every sum that follows a join or a fork and adds the values pairwise, in that order, itself: the same query
on the same data gives the same bytes, on every run.  The values move by a few parts in 1e11 at most from those of the
previous versions (1.1e-11 for geo_lisa on the municipalities), the effect of the new order of the additions; a test runs the operators many times on
one layer and compares the outputs.
