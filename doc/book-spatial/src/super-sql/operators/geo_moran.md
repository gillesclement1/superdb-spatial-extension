# geo_moran, geo_lisa

*Operators*

Moran's I: global spatial autocorrelation, and its local version (LISA) with the quadrant of each unit

## Synopsis

```
geo_moran <wid>
geo_lisa <wid>
```
```
input:      {id: any, v: number}
geo_moran:  {n, n_islands, I, EI, VI_norm, VI_rand, z_norm, z_rand, p_norm, p_rand, s0, s1, s2}   (one row)
geo_lisa:   {id, v, ii, e_ii, var_ii, z, p, quadrant: "HH" | "LL" | "HL" | "LH"}                 (one row per id)
```

Library: `geo-stats.spq` (with `geo-types.spq`, `geo.spq` and `geo-knn.spq`); the weights `<wid>` are in the table
`geo_weights` ([geo_weights_*](geo_weights.md)).  Equivalents in R: `spdep::moran.test(x, listw, randomisation,
zero.policy = TRUE, alternative = "two.sided")` and `spdep::localmoran(x, listw, zero.policy = TRUE)`.  No
equivalent in PostGIS.

## Description

**`geo_moran`** measures whether the values of neighbours resemble each other: with `z` the values less their
mean,

```
I = n / S0 × Σ w_ij z_i z_j / Σ z_i²
```

near `E(I) = -1 / (n - 1)` when the values are placed at random, above when similar values are neighbours, below
when neighbours differ.  The row gives the variance of I under two hypotheses, normality (`VI_norm`) and
randomisation (`VI_rand`, which uses the kurtosis of the values), each with its z and its two-sided p-value.
`S0` is the sum of the weights, `S1` the sum of `w_ij² + w_ij w_ji`, `S2` the sum over the units of (row sum +
column sum)²: the constants of moran.test. **Negative weights** are accepted, as spdep accepts them (a weight is any
number); a result that is not a finite number, as with weights that sum to 0, is an error.  As spdep with `adjust.n = TRUE`, `n` counts the units that have a
neighbour among the rows (`n_islands` the others), while the mean, `z` and the kurtosis use all the values.  An
error is returned when all the values are equal (Σz² at most 1e-20 Σv²: ten times 0.1 is constant, even though its
sum of squared deviations is not exactly 0 in binary), or when fewer than 4 units have a neighbour.  When a
variance of I is not above 0 (under randomisation, a strong kurtosis on few units can make it negative), its z and
p are null; R gives NaN.

**`geo_lisa`** splits I among the units (Anselin's local Moran, with spdep's defaults: the conditional
randomisation of Sokal, Oden and Thomson, `mlvar = TRUE`):

```
ii = z_i / m2 × Σ_j w_ij z_j               m2 = Σ z² / n
e_ii = -z_i² W_i / ((n - 1) m2)
var_ii = (z_i / m2)² n / (n - 2) (W_i2 - W_i² / (n - 1)) (m2 - z_i² / (n - 1))
```

with `W_i` and `W_i2` the sums of `w_ij` and `w_ij²` of the unit; `z = (ii - e_ii) / sqrt(var_ii)` and `p`
two-sided.  `quadrant` is spdep's `attr(, "quadr")$mean`: the first letter says whether the value is above the
mean of the values (H) or not (L), the second whether the spatial lag of the value is above the mean of the lags.
HH and LL are clusters, HL and LH outliers.  An island gives `ii` 0 and a null `z` and `p`; so does a unit whose
variance is 0 (a unit whose neighbours are all the other units, with row-standardised weights), where R gives an
infinite z.

The p-values are analytic: they assume the normal approximation, which is poor for few units or skewed values,
and they are not corrected for the number of local tests.  Permutation p-values (`moran.mc`, `localmoran_perm`)
are given by [geo_moran_mc and geo_lisa_perm](geo_moran_mc.md).

The weights are used as stored: for the usual statistic, standardise them by row (`geo_weights_row`) on the units
analysed.

**Units without a value.**  Leave them out before standardising the weights: `moran.test(…, na.action = na.omit)`
and the other functions of spdep standardise the rows again on the units kept, this library uses the weights as
stored.  Filter the units (`where v is not null`), build or restrict the matrix to them, then `geo_weights_row`;
a null or NaN value given to the statistic is left out and given back as an error row, but the weights of its
neighbours still count it in their row sums.

## Examples

---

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

The nine districts of [Spatial Statistics](../statistiques/intro.md), with their queen weights, binary and
standardised:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'reine' | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | count() by wid | sort wid"
```
```mdtest-output
{wid:"reine",count:40}
{wid:"reine_w",count:40}
```

---

Moran's I, normality and randomisation:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -f line -c "from quartiers | values {id, v} | geo_moran 'reine_w' | values f'I {round(I * 1e4) / 1e4} E(I) {round(EI * 1e4) / 1e4}: z {round(z_norm * 1e3) / 1e3} (normality), {round(z_rand * 1e3) / 1e3} (randomisation); p {round(p_rand * 1e5) / 1e5}'"
```
```mdtest-output
I 0.3159 E(I) -0.125: z 3.053 (normality), 3.143 (randomisation); p 0.00167
```

---

The local statistics of three districts:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_lisa 'reine_w' | where id in [1, 5, 9] | values {id, v, ii:round(ii * 1e4) / 1e4, z:round(z * 1e3) / 1e3, quadrant}"
```
```mdtest-output
{id:1,v:2.,ii:0.6544,z:1.521,quadrant:"LL"}
{id:5,v:5.,ii:-0.0026,z:null,quadrant:"LH"}
{id:9,v:12.,ii:1.0897,z:2.298,quadrant:"HH"}
```

The centre district (5) has every other district as a neighbour: its lag is the mean of the others, and its
variance is 0, so its z is null.
