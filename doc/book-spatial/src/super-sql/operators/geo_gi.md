# geo_gi, geo_gi_star

*Operators*

Getis and Ord's local G: hot spots and cold spots

## Synopsis

```
geo_gi <wid>
geo_gi_star <wid>
```
```
input:   {id: any, v: number}
output:  {id, v, g, e_g, var_g, z, p}     (one row per id)
```

Library: `geo-stats.spq` (with `geo-types.spq`, `geo.spq` and `geo-knn.spq`).  Equivalent in R: `spdep::localG(x, listw,
zero.policy = TRUE)`, its `internals` attribute for `g`, `e_g` and `var_g`; `geo_gi_star` is `localG` on
`include.self(nb)`.  No equivalent in PostGIS.

## Description

Gi compares the sum of the values around a unit with what the same weights would collect at random.  `geo_gi`
leaves the unit out (pairs `(i, i)` of the weights are ignored); `geo_gi_star` counts it, with the weight of the
pair `(i, i)` when the matrix has one and 1 otherwise: with binary weights (spdep's `nb2listw(include.self(nb),
style = "B")`), nothing to add; for standardised weights that include the unit, load the pairs `(i, i)` with
[geo_weights_self](geo_weights.md) before `geo_weights_row`.

```
G*i: x̄, s² over all the values             EG = W_i x̄     VG = s² (n S1_i - W_i²) / (n - 1)
Gi:  x̄_i, s_i² over the other values        EG = W_i x̄_i   VG = s_i² ((n - 1) S1_i - W_i²) / (n - 2)
z = (Σ_j w_ij x_j - EG) / sqrt(VG)
```

with `W_i` and `S1_i` the sums of the unit's weights and squared weights, s² with divisor n.  `g` is the lag
divided by the sum of the values (without `x_i` for Gi), `e_g` and `var_g` its expectation and variance, `p`
two-sided.  A positive z is a hot spot (high values around the unit), a negative one a cold spot.  `z` and `p`
are null when the variance is 0 (an island for Gi; for G*i, a unit whose neighbours are all the units; or values
that are all equal).  The values should be positive counts or amounts: G is a share of their total.

The means, variances and `lag - EG` are computed from the deviations of the values to the smallest of them, not
from Σx² - n x̄²: values such as 1e9 + 3, 1e9 + 1, … keep all their digits (spdep's localG gives NaN and Inf for
some units there, and the same z as the extension once 1e9 is subtracted).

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

Gi* on the binary weights, and Gi on the standardised ones:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_gi_star 'reine' | where id in [1, 9] | values {id, g:round(g * 1e4) / 1e4, z:round(z * 1e3) / 1e3, p:round(p * 1e4) / 1e4}"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_gi 'reine_w' | where id in [1, 9] | values {id, z:round(z * 1e3) / 1e3}"
```
```mdtest-output
{id:1,g:0.2653,z:-1.815,p:0.0696}
{id:9,g:0.6735,z:2.32,p:0.0203}
{id:1,z:-1.521}
{id:9,z:2.298}
```

District 9 and its neighbours hold the high values: a hot spot; district 1 a cold spot.
