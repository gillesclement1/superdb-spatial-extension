# geo_geary

*Operator*

Geary's C: global spatial autocorrelation from the differences between neighbours

## Synopsis

```
geo_geary <wid>
```
```
input:   {id: any, v: number}
output:  {n, n_islands, C, EC, VC_rand, VC_norm, z_rand, z_norm, p_rand, p_norm, p_rand_greater, p_norm_greater}   (one row)
```

Library: `geo-autocorr.spq` (with `geo-types.spq`, `geo.spq`, `geo-knn.spq` and `geo-stats.spq`); the weights `<wid>` are in the
table `geo_weights` ([geo_weights_*](geo_weights.md)).  Equivalent in R: `spdep::geary.test(x, listw, randomisation,
zero.policy = TRUE)`.  No equivalent in PostGIS.

## Description

Where [Moran's I](geo_moran.md) multiplies the deviations of neighbours, Geary's C squares their differences:

```
C = (n - 1) / (2 S0) × Σ w_ij (v_i - v_j)² / Σ z_i²
```

with `z` the values less their mean and `S0` the sum of the weights. **Negative weights** are accepted, as spdep accepts them (a weight is any number: an inverse distance, a
contrast); only weights that sum to 0 or less (S0 ≤ 0) are refused, and a result that is not a finite number is an
error.  `E(C) = 1` when the values are placed at
random; below 1, neighbours resemble each other (positive autocorrelation); above, they differ.  C is more
sensitive than I to differences between close neighbours, I to the overall pattern.  The variance of C is given
under randomisation (`VC_rand`, with the kurtosis of the values) and under normality (`VC_norm`), with spdep's
formulas; `z = (1 - C) / sqrt(VC)`, positive for positive autocorrelation, as spdep.  `p_*` are two-sided, and
`p_*_greater` one-sided toward positive autocorrelation (spdep's default alternative, "greater").

As spdep (`adjust.n = TRUE`), `n` counts the units that have a neighbour among the rows (`n_islands` the
others), and the kurtosis uses that n; geary.test keeps the number of all the units in a few terms of the
variance, and so does the extension.  The values are taken from their smallest one before centring, so that 1e9
+ small numbers keep their digits.  All equal values (variance 0) or fewer than 4 units with a neighbour are an
error; a null or NaN value is left out and given back as an error.  On the 1,281 municipalities of Québec (queen,
by row): 0.02 s, every number within 1e-13 of R's.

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

The nine districts of [Spatial Statistics](../statistiques/intro.md), with their queen weights:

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

Geary's C of the values, on the weights by row: well below 1, neighbours resemble each other.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from quartiers | values {id, v} | geo_geary 'reine_w' | values {n, C:round(C * 1e4) / 1e4, z_rand:round(z_rand * 1e3) / 1e3, p_rand:round(p_rand * 1e5) / 1e5, p_rand_greater:round(p_rand_greater * 1e5) / 1e5}"
```
```mdtest-output
{n:9,C:0.4866,z_rand:2.827,p_rand:0.0047,p_rand_greater:0.00235}
```
