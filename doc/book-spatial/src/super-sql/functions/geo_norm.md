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

## The chi-squared distribution

```
geo_chisq_cdf(x float64, df float64) -> float64     P(X <= x), X chi-squared with df degrees of freedom
geo_chisq_sf(x float64, df float64) -> float64      P(X > x)
```

Equivalent in R: `pchisq(x, df)` and `pchisq(x, df, lower.tail = FALSE)`.  The regularised incomplete gamma
function `P(df / 2, x / 2)`: its series below `df / 2 + 1`, Lentz's continued fraction above (Numerical Recipes,
3rd ed., 6.2), ln Γ by Lanczos (6.1); the smaller tail is computed directly, so a tiny p-value keeps its digits.
Against R on a grid of quantiles from 1e-6 to 1 - 1e-9: a relative error below 4e-15 up to 24 degrees of freedom,
1e-12 at 1,000, 8e-12 at 9,999 (the error of ln Γ grows with its argument).  null for a null argument or `df` not
above 0; 1 (sf) or 0 (cdf) for x at or below 0.  [geo_quadrat_test](../operators/geo_quadrat_test.md) uses them.

```mdtest-command dir=lib
super -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values geo_chisq_sf(3.841458820694124, 1), geo_chisq_cdf(0.6, 2), geo_chisq_sf(50.0, 3)"
```
```mdtest-output
0.05000000000000009
0.25918177931828207
7.989179244951469e-11
```

`3.84` is the 95 % quantile of one degree of freedom; with two, `P(X <= x) = 1 - exp(-x / 2)`.
