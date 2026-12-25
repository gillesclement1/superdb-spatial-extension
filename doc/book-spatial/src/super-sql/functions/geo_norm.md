# geo_norm_sf, geo_norm_cdf, geo_norm_p2

*Functions*

The standard normal distribution, for p-values

## Synopsis

```
geo_norm_cdf(x float64) -> float64     P(Z <= x)
geo_norm_sf(x float64) -> float64      P(Z > x)
geo_norm_p2(z float64) -> float64      2 P(Z > |z|), the two-sided p-value of z
```

Library: `geo-stats.spq` (with `geo-types.spq`).  Equivalent in R: `pnorm(x)`, `pnorm(x, lower.tail = FALSE)`, `2 * pnorm(abs(z),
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
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values geo_norm_cdf(1.96), geo_norm_sf(1.96), geo_norm_p2(-1.96), geo_norm_sf(30.0)"
```
```mdtest-output
0.9750021048517796
0.024997895148220428
0.049995790296440856
4.906713927148187e-198
```

### Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

**The p-value of a hot spot.**  Gi* gave Sainte-Marie a z of 3.65 ([geo_gi](../operators/geo_gi.md#common-uses)): its two-sided p-value, and the one-sided one for "hotter than chance":

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values {p_two_sided:geo_norm_p2(3.65), p_hot:geo_norm_sf(3.65)}"
```
```mdtest-output
{p_two_sided:0.0002622403088409693,p_hot:0.00013112015442048465}
```

---

**The z thresholds of a map**, checked: the share of a normal below each level of confidence of a hot-spot map:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values [1.65, 1.96, 2.58] | unnest this | values {z:this, below:round(geo_norm_cdf(this) * 1000) / 1000}"
```
```mdtest-output
{z:1.65,below:0.951}
{z:1.96,below:0.975}
{z:2.58,below:0.995}
```

## The chi-squared distribution

```
geo_chisq_cdf(x float64, df float64) -> float64     P(X <= x), X chi-squared with df degrees of freedom
geo_chisq_sf(x float64, df float64) -> float64      P(X > x)
```

Equivalent in R: `pchisq(x, df)` and `pchisq(x, df, lower.tail = FALSE)`.  The regularised incomplete gamma
function `P(df / 2, x / 2)`: its series below `df / 2 + 1`, Lentz's continued fraction above (Numerical Recipes,
3rd ed., 6.2), ln Γ by Lanczos (6.1); the smaller tail is computed directly, so a tiny p-value keeps its digits.
Above 400 degrees of freedom, near the mean (`x` within 40 % of `df`), where the series and the fraction would need
tens of thousands of terms, Temme's uniform asymptotic expansion (DiDonato and Morris 1986, with Boost.Math's
coefficients).  Against R on 377 points, 29 values of `df` from 0.5 to 10,000,000 and tails from 1e-100 to 1 -
1e-10 (`validation/geostat/chisq-grid.R`): a relative error of the smaller tail below 1.2e-12, an absolute one
below 3e-15.  null for a null argument, or a `df` not above 0 or infinite; 1 (sf) or 0 (cdf) for x at or below
0.  [geo_quadrat_test](../operators/geo_quadrat_test.md) uses them.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values geo_chisq_sf(3.841458820694124, 1), geo_chisq_cdf(0.6, 2), geo_chisq_sf(50.0, 3)"
```
```mdtest-output
0.05000000000000009
0.25918177931828207
7.989179244951469e-11
```

`3.84` is the 95 % quantile of one degree of freedom; with two, `P(X <= x) = 1 - exp(-x / 2)`.

### Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

**The p-value of a quadrat count.**  20 contaminated sites in 6 tiles gave X² = 27.1 with 5 degrees of freedom ([geo_quadrat_test](../operators/geo_quadrat_test.md#common-uses)):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values round(geo_chisq_sf(27.1, 5) * 1e5) / 1e5"
```
```mdtest-output
5e-05
```

Far below 0.05: the sites are not spread evenly.
