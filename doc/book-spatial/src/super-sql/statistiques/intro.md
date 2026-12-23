# Spatial Statistics

Are high values next to high values?  Where are the hot spots?  Which small towns have a rate that only looks
extreme because they are small?  Where is the centre of a set of places, and how spread out?  These questions are
answered in R by `spdep`, `spatstat` and `aspace`; PostGIS has no function for them.  The extension gives the
same numbers as R, computed in SuperSQL on the rows of a database.

**Under `super db` only, on the branch `main`.**  The operators that take a set of weights (geo_spatial_lag, geo_moran, geo_lisa, geo_moran_mc, geo_lisa_perm, geo_geary, geo_joincount, geo_lee, geo_gi, geo_gi_star, geo_eb_rate, geo_emerging_hotspots), [geo_weights_knn and geo_weights_dist](../operators/geo_weights.md) and [geo_kde](../operators/geo_kde.md) read tables of the database (geo_weights, geo_knn_points, geo_knn_counts), always
on its branch `main` (`from <table>@main`).  They run only under `super db`; under `super -c` the query stops
before it reads anything, and the first line of the error is

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
current directory instead, and reread it once per input row: wrong results ([Changes](../../changes.md)).

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [geo_weights_*](../operators/geo_weights.md) | operators | which units are neighbours, and with what weight | `spdep::poly2nb`, `knn2nb`, `dnearneigh`, `nb2listw` |
| [geo_spatial_lag](../operators/geo_weights.md#geo_spatial_lag) | operator | the weighted sum of the neighbours' values | `spdep::lag.listw` |
| [geo_moran, geo_lisa](../operators/geo_moran.md) | operators | global and local spatial autocorrelation | `spdep::moran.test`, `localmoran` |
| [geo_moran_mc, geo_lisa_perm](../operators/geo_moran_mc.md) | operators | the same, p-values by permutation (reproducible from a seed) | `spdep::moran.mc`, `localmoran_perm` |
| [geo_geary](../operators/geo_geary.md) | operator | autocorrelation from the differences between neighbours | `spdep::geary.test` |
| [geo_joincount](../operators/geo_joincount.md) | operator | units of the same category side by side | `spdep::joincount.test` |
| [geo_lee](../operators/geo_lee.md) | operator | two values varying together across neighbourhoods | `spdep::lee.test` |
| [geo_idw](../operators/geo_idw.md) | operator | a value at any place from the points around it | `gstat::idw` |
| [geo_variogram, geo_variogram_fit](../operators/geo_variogram.md) | operators | the semivariogram and its model | `gstat::variogram`, `fit.variogram` |
| [geo_krige_points, geo_krige_cv, geo_idw_cv](../operators/geo_krige.md) | operators | a value at any place from the variogram, how sure it is, and which method errs less | `gstat::krige`, `krige.cv` |
| [geo_tps_points](../operators/geo_tps.md) | operator | a smooth surface through the points, or near them (thin plate spline) | `fields::Tps` |
| [geo_gwss](../operators/geo_gwss.md) | operator | local means, spreads and correlations | `GWmodel::gwss` |
| [geo_gwr, geo_gwr_bw](../operators/geo_gwr.md) | operators | a regression whose slopes vary in space, and its bandwidth | `GWmodel::gwr.basic`, `bw.gwr` |
| [geo_emerging_hotspots](../operators/geo_emerging_hotspots.md) | operator | hot and cold spots over time, and their trend | `sfdep::emerging_hotspot_analysis` |
| [geo_gi, geo_gi_star](../operators/geo_gi.md) | operators | hot spots and cold spots | `spdep::localG` |
| [geo_eb_rate](../operators/geo_eb_rate.md) | operator | rates of small populations, smoothed | `spdep::EBest`, `EBlocal` |
| [geo_mean_center, geo_std_distance, geo_std_ellipse](../operators/geo_centrography.md) | operators | centre, spread and direction of points | `aspace::calc_mnc`, `calc_sdd`, `calc_sde` |
| [geo_kde, geo_kde_sum, geo_kde_bandwidth](../operators/geo_kde.md) | operators | density of points (quartic kernel) | `spatstat::density.ppp`, `bw.scott`, `bw.nrd0` |
| [geo_clark_evans](../operators/geo_clark_evans.md) | operator | clustered, random or regular points | `spatstat::clarkevans.test` |
| [geo_kest](../operators/geo_kest.md) | operator | the same at each distance, with edge corrections (Ripley's K and L) | `spatstat::Kest`, `Lest` |
| [geo_quadrat_test](../operators/geo_quadrat_test.md) | operator | points spread evenly over a grid of quadrats, or not | `spatstat::quadrat.test` |
| [geo_relrisk, geo_relrisk_bw](../operators/geo_relrisk.md) | operators | where cases are more frequent than controls, and the bandwidth | `spatstat::relrisk`, `bw.relrisk` |
| [geo_norm_sf, geo_norm_cdf, geo_norm_p2, geo_chisq_sf, geo_chisq_cdf](../functions/geo_norm.md) | functions | the normal and chi-squared distributions, for p-values | `pnorm`, `pchisq` |
| [st_geometricmedian, geo_square_grid, st_generatepoints](../functions/st_points.md) | functions, operator | median point, square grid, random points | (PostGIS: `ST_GeometricMedian`, `ST_SquareGrid`, `ST_GeneratePoints`) |

## Weights in a table

Every statistic of autocorrelation compares each unit with its neighbours.  The neighbours and their weights are a
**spatial weights matrix**, almost all zeros; the extension keeps only its non-zero cells, as rows `{wid, i, j, w}`
of one table, `geo_weights`, shared by every matrix of the database: `wid` names the matrix, `j` is a neighbour of
`i` and `w` its weight.  It is R's `listw` object as a table: built once, kept, read by every statistic, and
inspected with ordinary queries.  An id without a row is an **island**, a unit without neighbours.

The statistics read rows `{id, v}` (a unit and its value) and the name of a matrix.  Only the pairs whose two ends
are among the rows count: a filter on the values is a filter on the matrix too (but the row sums of standardised
weights are not recomputed: standardise after choosing the units, see [geo_weights_row](../operators/geo_weights.md#geo_weights_row)).

## The same numbers as R

The formulas and conventions are spdep's, spatstat's and aspace's, option for option (R's defaults, unless a page
says otherwise), and `validation/geostat/validate.sh` compares every number with R's on test data: neighbours
identical, statistics within a relative 1e-12 or better.  p-values are analytic (the normal approximation), two-sided,
except those of the permutation tests: `validation/geostat/validate2.sh` checks these on the extension's own
permutations (R applies spdep's statistic to them: the same numbers) and against R's (within the Monte Carlo
error).  `validation/geostat/validate3.sh` checks kriging and the cross-validations against gstat, and the relative
risk against spatstat.  The page of each operator names the R call it reproduces.

## Example: autocorrelation of nine districts

```mdtest-input quartiers.json
{"id":1,"v":2.0,"events":2,"pop":400,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.8],[-71.24,46.8],[-71.24,46.81],[-71.25,46.81],[-71.25,46.8]]]}}
{"id":2,"v":3.0,"events":0,"pop":150,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.8],[-71.23,46.8],[-71.23,46.81],[-71.24,46.81],[-71.24,46.8]]]}}
{"id":3,"v":4.0,"events":5,"pop":900,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.8],[-71.22,46.8],[-71.22,46.81],[-71.23,46.81],[-71.23,46.8]]]}}
{"id":4,"v":3.0,"events":1,"pop":300,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.81],[-71.24,46.81],[-71.24,46.82],[-71.25,46.82],[-71.25,46.81]]]}}
{"id":5,"v":5.0,"events":8,"pop":1200,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.81],[-71.23,46.81],[-71.23,46.82],[-71.24,46.82],[-71.24,46.81]]]}}
{"id":6,"v":8.0,"events":3,"pop":250,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.81],[-71.22,46.81],[-71.22,46.82],[-71.23,46.82],[-71.23,46.81]]]}}
{"id":7,"v":4.0,"events":0,"pop":80,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.82],[-71.24,46.82],[-71.24,46.83],[-71.25,46.83],[-71.25,46.82]]]}}
{"id":8,"v":8.0,"events":6,"pop":700,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.82],[-71.23,46.82],[-71.23,46.83],[-71.24,46.83],[-71.24,46.82]]]}}
{"id":9,"v":12.0,"events":12,"pop":1500,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.82],[-71.22,46.82],[-71.22,46.83],[-71.23,46.83],[-71.23,46.82]]]}}
```

Nine square districts in a 3 × 3 grid, numbered from the south-west; `v` is a value per district, higher to the
north-east:

```
7: 4   8: 8   9: 12
4: 3   5: 5   6: 8
1: 2   2: 3   3: 4
```

Create a database with the table of weights, load the districts and build their neighbours (queen contiguity: a
shared corner is enough), then the same weights standardised by row (each row sums to 1, R's style `"W"`):

```mdtest-command dir=lib
super db init -q ~/lake
super db -attach ~/lake create -q -orderby wid geo_weights
super db -attach ~/lake create -q -orderby id quartiers
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'reine' | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'reine' and i == 5 | values j"
```
```mdtest-output
1
2
3
4
6
7
8
9
```

The centre district has all eight others as neighbours.

---

Moran's I over the grid:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_moran 'reine_w' | values {n, I:round(I * 1000) / 1000, z:round(z_rand * 100) / 100, p:round(p_rand * 1000) / 1000}"
```
```mdtest-output
{n:9,I:0.316,z:3.14,p:0.002}
```

I is positive, well above its expectation under no autocorrelation (-1 / (n - 1) = -0.125): similar values are
next to each other.  R gives the same with `moran.test(v, nb2listw(poly2nb(sf, queen = TRUE)), alternative =
"two.sided")`.  With nine units the normal approximation is rough; it is the method of the example, not a
recommendation.

---

The local statistic says where: each district against its neighbours, with its quadrant (its value and the mean of
its neighbours, each high or low against the averages):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_lisa 'reine_w' | values {id, ii:round(ii * 100) / 100, p:round(p * 1000) / 1000, quadrant}"
```
```mdtest-output
{id:1,ii:0.65,p:0.128,quadrant:"LL"}
{id:2,ii:0.27,p:0.138,quadrant:"LL"}
{id:3,ii:0.02,p:0.852,quadrant:"LL"}
{id:4,ii:0.27,p:0.138,quadrant:"LL"}
{id:5,ii:-0.,p:null,quadrant:"LH"}
{id:6,ii:0.26,p:0.16,quadrant:"HH"}
{id:7,ii:0.02,p:0.852,quadrant:"LL"}
{id:8,ii:0.26,p:0.16,quadrant:"HH"}
{id:9,ii:1.09,p:0.022,quadrant:"HH"}
```

District 9 is a high value among high values (HH), district 1 a low value among low ones (LL).  The p-values are
not corrected for the many tests made at once: read them as a ranking, not as nine independent tests.

---

The hot spots by Getis and Ord's G*i, on the binary weights (the district itself counts, with weight 1):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_gi_star 'reine' | values {id, z:round(z * 100) / 100}"
```
```mdtest-output
{id:1,z:-1.81}
{id:2,z:-1.67}
{id:3,z:-0.37}
{id:4,z:-1.67}
{id:5,z:null}
{id:6,z:1.6}
{id:7,z:-0.37}
{id:8,z:1.6}
{id:9,z:2.32}
```

A positive z marks a concentration of high values around the district (a hot spot), a negative one of low values.

## Example: points

[geo_mean_center](../operators/geo_centrography.md), [geo_std_ellipse](../operators/geo_centrography.md#geo_std_ellipse),
[geo_kde](../operators/geo_kde.md) and [geo_clark_evans](../operators/geo_clark_evans.md) describe a set of
points: where it is, how spread out and in which direction, where it is dense, and whether the points are closer
to each other than chance would put them.  Their pages give an example each.
