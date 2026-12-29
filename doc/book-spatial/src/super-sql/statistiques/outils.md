# Distributions and Helpers

The p-values of the tests, and points to test with.

These are reference tools, used by the other pages and by queries that compute their own tests; they are not steps
of an analysis.  A p-value is the probability, under the null hypothesis, of a result at least as extreme: one tail
(cumulative or exceedance) or two (two-sided), as each page says.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [spatial.norm_sf, spatial.norm_cdf, spatial.norm_p2, spatial.chisq_sf, spatial.chisq_cdf](../functions/geo_norm.md) | functions | the normal and chi-squared distributions, for p-values | `pnorm`, `pchisq` |
| [spatial.geometricmedian, spatial.square_grid, spatial.generatepoints](../functions/st_points.md) | functions, operator | median point, square grid, random points | (PostGIS: `ST_GeometricMedian`, `ST_SquareGrid`, `ST_GeneratePoints`) |
