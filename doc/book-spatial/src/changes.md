# Changes

## Spatial statistics, lot 3

New operators, each checked against R: [geo_krige_points, geo_krige_cv and
geo_idw_cv](super-sql/operators/geo_krige.md) (gstat's krige and krige.cv), [geo_relrisk and
geo_relrisk_bw](super-sql/operators/geo_relrisk.md) (spatstat's relrisk and bw.relrisk),
[geo_tps_points](super-sql/operators/geo_tps.md) (fields' Tps).  `validation/geostat/validate3.sh` compares 20,761
numbers with R's: the largest relative gap is 4e-11 for kriging and its cross-validation, 6e-11 for the relative
risk, 2e-10 for the thin plate spline (2.2e-9 for one badly conditioned case, below).  The first two come from
the projection, not from the computation: the extension's projections differ from PROJ's by nanometres (UTM:
0.12 mm), and with the same coordinates the gaps fall to 5e-15 (kriging) and 6e-14 (relative risk).  The spline's
come from the conditioning of its system: they fall as LAMBDA grows (2e-13 at 10,000,000 on the 400 test points),
and stay within 2e-11 on meuse.  The residuals and zscores of the cross-validations, small
differences of two values, are compared relative to the observed value.  `validation/geostat/determinism.sh` runs
the six operators 20 times on 900 points (geo_relrisk_bw with both methods): the same bytes on every run.

**Kriging: ordinary, by point, from a model of geo_variogram_fit.**  The model is the record that
[geo_variogram_fit](super-sql/operators/geo_variogram.md) gives (spherical, exponential or Gaussian), so that the
variogram, its fit and the kriging follow each other in one database.  The points and targets are given in lon/lat
and projected to an EPSG in metres, as geo_idw_points; with a MAXDIST, a target meets only the points of the 9
cells around it.  Universal kriging (a trend), block kriging and cokriging are left out.  The system of each target
is solved by a Cholesky elimination, with gstat's formulas for the mean, the prediction and the variance.

**A target alone, in blocks, at most 300 points.**  A SuperSQL function applied to a batch of rows runs on all of
them together, and a recursion keeps its arguments until it returns: solved that way, 100 targets of 300 points
took 5.7 GB.  The system of a target is now solved alone (in a subquery) and in blocks of 16 steps: 233 MB for the
same 100 targets, whatever their number.  A target with more than 300 points is refused (one error, no
prediction), and so are more than 20,000,000 pairs to examine.  The time grows as n³: at 300 points, 0.5 to 0.9 s
a target (51 s for 100 targets, gstat 0.15 s), 0.14 s at 150, 0.03 s at 75.  It is the arithmetic of the
elimination, evaluated one number at a time, and not the subqueries: their fixed cost is that of the 75 points.

**Singular systems and variances 0 are errors.**  Two points at the same place among the neighbours of a target
make its system singular, nugget or not (gstat takes their covariance as the full sill): that target is an error
(gstat: NA and a warning), and so is a Gaussian model without nugget on points too close.  A variance below 1e-12
of the sill is rounding (a target at a data point) and is set to 0; in the cross-validation, a point whose twin
gives it a variance 0 has no zscore, and is an error.

**Cross-validation: leave-one-out.**  Each point is predicted from all the others (krige.cv's default nfold);
geo_idw_cv gives the prediction of geo_idw on the same pairs.

**Relative risk: the Gaussian kernel, at the points and at targets.**  At a point, from the others (relrisk at the
points); at a target, from all the points (spatstat's densityfun of each type).  The cutoffs are spatstat's (8
sigma; at the points at least twice the largest nearest-neighbour distance, 1.1 times for least squares).  The
uniform edge correction divides both densities by the same mass: it cancels in p and rr, so geo_relrisk needs no
window.  The standard errors (`se = TRUE`), the pixel images and the weighted least squares of bw.relrisk are left
out.  The sums are scaled by the weight of the nearest point, so that they never underflow: spatstat, below 8
machine epsilons (a threshold that depends on the unit of the coordinates), gives p the type of the nearest point;
here p is computed.  A place where the controls weigh nothing (an infinite rr) or a target with no point within 8
sigma is an error, never an infinite number.  All the pairs are formed: more than 20,000,000 is refused.

**geo_relrisk_bw: the sums of its method only.**  The pairs and their distances are formed once (0.5 s on the
1,334 municipal centroids); the time went to the weights and the sums of each point at each of the 32 bandwidths,
which computed the sums of both methods, over all the points.  Each method now computes its own sums, and the
weights only within its cutoffs: 25 s became 12.6 s (likelihood) and 13.2 s (least squares), for the same
numbers.  The likelihood gives the same bytes; least squares one cv in 32 that moves by its last bit (the mean of
the squares is summed in the order of its values, which no longer depends on the likelihood's).

**The thin plate spline first, the tension later.**  The regularized spline with tension (Mitasova and Mitas,
1993) has no implementation in R: its reference is GRASS's v.surf.rst, and a transcription of the paper in R
would not be one.  The thin plate spline has its reference, fields' Tps: geo_tps_points is that spline, with
fields' kernel and `scale.type = "unscaled"` (coordinates in metres, as every other operator), so that its LAMBDA
is fields' lambda.  The constraint on the coefficients is solved by three anchors and their barycentric
coordinates, which keeps the system positive definite for a Cholesky elimination (the same, by blocks, as
kriging's).  The spline is global, as Tps: at most 500 points (4.6 s and 560 MB).  LAMBDA is a parameter: Tps's
choice by generalised cross-validation (an optimiser) is left out.  With LAMBDA 0, which Tps refuses, the
reference solves the same equations in R; on the 400 test points that system is badly conditioned (points 42 m
apart in 85 km, condition 1e7): R passes through its points within 2e-9, the extension within 8e-10, and they are
compared within 1e-8 there, reported apart.

**For the tension, the comparison needs** GRASS 8 installed outside Homebrew (OSGeo's installer), and a script
that imports pts.jsonl and meuse.jsonl into a location in their EPSG, runs `v.surf.rst` with `tension` and
`smooth` given, one segment (`segmax` and `npmin` above the number of points, so that the spline is global) and
the targets as a point layer, and writes its values to `expected-r3-rst.jsonl`.

**The review of lot 3: no NaN, whatever the scale.**  Before publication, a review found numbers that gave NaN
without an error, and a wrong kriging without an error; each case is now an edge case of
`validation/geostat/edge3.sh`, with a check that none of their outputs holds a NaN or an infinite number.  They are
fixed by working at the scale of the data rather than by bounds:
- IDW (geo_idw, geo_idw_points, geo_idw_cv): with P 110 on points 1 km apart, every d^-P underflowed to 0, and
  the prediction was 0 / 0.  The weights are now relative to the nearest point, (d_min / d)^P: at most 1, and 1
  for the nearest, so that their sum is at least 1 (the same predictions, to rounding).
- The relative risk: with a sigma of 1e-200 metres, 2 sigma² was 0.  The weights are computed as
  exp(-((d - d_min) / sigma) ((d + d_min) / sigma) / 2): p is the type of the nearest point.
- Kriging: with a sill below about 1e-155, the products of the elimination underflowed (with a psill of 1e-200, a
  prediction of 5.41 instead of 1.577, and a variance 0), and a sill of 1e-310 gave NaN.  The model is divided by
  its sill before the systems are built, and the variance multiplied back: the prediction does not depend on that
  scale.  The zscores of geo_krige_cv come from the variance in units of the sill; one beyond the largest number
  (a sill near 1e-308) is an error.
- The thin plate spline: with LAMBDA 1e200, the elimination overflowed, and the error spoke of two points at the
  same place with LAMBDA 0.  The system is divided by its largest diagonal: LAMBDA goes up to 1e300 (at 1e200, the
  least squares plane), and a singular system with LAMBDA above 0 has its own message.

**Identifiers given twice, coordinates out of range, the cost of kriging.**  An identifier given twice (tid, cid or
pid) is now one error that names it, and its rows are left out.  A longitude outside [-180, 180] or a latitude
outside [-90, 90] is refused (it was projected to some place), in lot 3 and in the operators of lots 1 and 2 that
take lon and lat (geo_mean_center, geo_std_distance, geo_std_ellipse, geo_kde_bandwidth, the centres of geo_kde,
geo_kest, geo_quadrat_test, geo_idw_points and geo_variogram).  Kriging refuses more than 20,000,000,000 for the sum over the targets of n³ + 120,000:
the fixed part per target holds the limit for small n, where the time per unit of n³ grows (the review measured
30 points and 660,000 targets, 820 s, under a bound on n³ alone; they are now refused at once).  The worst cases
allowed take 158 s (136,054 targets of 30 points) and 381 s (737 targets of 300 points); the memory reaches 4.4 GB at the limit of 20,000,000 pairs.

**Sums sorted by themselves, and super db checked against super -c.**  The parallel plan of `super db` splits an
aggregate that follows a fork and a sort into partials, one per branch, and puts their arrays end to end in the
order of the branches: collect then keeps the sorted order only within a branch (`super -c` is not affected).  The rule
"sort, then collect, then _gs_sum" was therefore fragile.  Every array that comes from a collect is now summed with
`_gs_fsum` (geo.spq: sorted, then summed pairwise, the function of the types' branch; `_gs_sum` moves to geo.spq
with it), and every collected array whose order matters is sorted again after the aggregate (the pairs of
geo_moran_mc, its simulated values, the bins of geo_variogram_fit, the neighbours of geo_emerging_hotspots, the
points of geo_tps_points, the bandwidths of geo_relrisk_bw, by their index k: `sort this` orders a record with a float field by
its bytes, not by its value); the sorts before the aggregates no longer matter for
the sums (three that only ordered a collected array are gone; the others stay, for now: they cost little).  geo_idw breaks the ties of its pairs by v after d and tid.
`validation/geostat/determinism.sh` runs under `LC_ALL=C` (it failed in fr_CA) and compares the output of `super
db`, on a lake of several objects and its default parallelism, with a reading in order: `super -c` on the same rows
for geo_krige_cv and geo_idw_points, a lake of one object for geo_moran, geo_geary and geo_lisa_perm (they read the
pool geo_weights, which `super -c` reads again for each input row inside an operator): the same bytes.  The sums of
geo_variogram move in their last bits (now summed in sorted order); on the example of geo_krige, whose fit is not
unique (one bin under the range: the same weighted error, 0.0054342759134106, for a family of models), the fit moves
from nugget 44.8, psill 232.2, range 4613 to 27.8, 249.3, 4443.

**Changed in lot 2.**  [geo_idw and geo_idw_points](super-sql/operators/geo_idw.md) sum their weights with `_gs_sum`
(pairwise, in the order of the points) instead of the aggregate's sum, as every other sum of the library, and their
weights are relative to the nearest point (above).  Against the published lot 2, on the 150 predictions of
`validate2.sh` (30 targets, 5 configurations), 95 move, by 2.6e-15 at most; the review measured 3.7e-15 at worst
on its own targets.  geo_idw_cv gives the same bytes as geo_idw.  EPSG 900913, the old code of Web Mercator, was
accepted by [geo_kest](super-sql/operators/geo_kest.md), [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md),
[geo_variogram](super-sql/operators/geo_variogram.md) and geo_idw_points, which refused 3857: it is refused too,
with a message that names it.  geo_idw_points refuses a tid or a cid given twice, as the operators of lot 3 (one
error that names it; its rows are left out).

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
