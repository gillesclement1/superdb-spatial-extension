# geo_norm_sf, geo_norm_cdf, geo_norm_p2

*Functions*

The standard normal distribution, for p-values

## Synopsis

```
geo_norm_cdf(x float64) -> float64     P(Z <= x)
geo_norm_sf(x float64) -> float64      P(Z > x)
geo_norm_p2(z float64) -> float64      2 P(Z > |z|), the two-sided p-value of z
```

Library: `geo-stats.spq`.  Equivalent in R: `pnorm(x)`, `pnorm(x, lower.tail = FALSE)`, `2 * pnorm(abs(z),
lower.tail = FALSE)`.  SuperDB has no `erf`.

## Description

W. J. Cody's rational approximations (1969), with the coefficients and the three ranges of R's `pnorm`
(`nmath/pnorm.c`): the same values as R to the last bit on the values tested, a relative error near 1e-16, also
far in the tails (`geo_norm_sf(30)` is 4.9e-198, where `1 - geo_norm_cdf(30)` would be 0).  0 beyond 38.47.
A null gives null and NaN gives NaN, whatever the build (SuperDB makes NaN equal to itself and orders it above the
numbers, as Postgres does, since super #7687: the test does not rely on `x != x` alone).  The statistics of [Spatial Statistics](../statistiques/intro.md) use them for
their p-values.

## Examples

```mdtest-command dir=lib
super -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values geo_norm_cdf(1.96), geo_norm_sf(1.96), geo_norm_p2(-1.96), geo_norm_sf(30.0)"
```
```mdtest-output
0.9750021048517796
0.024997895148220428
0.049995790296440856
4.906713927148187e-198
```
