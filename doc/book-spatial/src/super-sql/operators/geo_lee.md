# geo_lee

*Operator*

Lee's L: bivariate spatial association, do two values vary together across neighbourhoods

## Synopsis

```
geo_lee <wid>
```
```
input:   {id: any, x: number, y: number}
output:  {n, L, EL, VL, z, p_greater, p}       (one row)
```

Library: `geo-autocorr.spq` (with `geo-types.spq`, `geo.spq`, `geo-knn.spq` and `geo-stats.spq`).  Equivalent in R:
`spdep::lee.test(x, y, listw, zero.policy = TRUE)`.  No equivalent in PostGIS.

## Description

Lee (2001) combines Pearson's correlation with Moran's I: the correlation of the spatial lags of x and y,

```
L = n / Σ_i (Σ_j w_ij)² × Σ_i (Σ_j w_ij zx_j)(Σ_j w_ij zy_j) / sqrt(Σ zx² Σ zy²)
```

with `zx` and `zy` the values less their means.  L is high when the neighbourhoods where x is high are those where
y is high.  With x = y it measures the autocorrelation of one value.  `EL` and `VL` are the expectation and
variance under randomisation, from spdep's `EGamma` and `VarGamma`; spdep builds the full n × n matrix W'W for
them, the extension the same quantities in closed form from the pairs.  `z = (L - EL) / sqrt(VL)`, `p_greater`
one-sided (spdep's default), `p` two-sided.

As lee.test, `n` counts all the units, also those without a neighbour (their lag is 0).  Fewer than 4 units, x or
y constant, or no unit with a neighbour, is an error; a null, NaN or non-numeric x or y is left out and given back
as an error.  On the 1,281 municipalities of Québec: 0.02 s (R: 0.18 s), every number within 1e-13.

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

The nine districts, with their queen weights:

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

The values against the number of events, on the weights by row:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from quartiers | values {id, x:v, y:events} | geo_lee 'reine_w' | values {n, L:round(L * 1e4) / 1e4, EL:round(EL * 1e4) / 1e4, z:round(z * 1e3) / 1e3, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:9,L:0.0786,EL:0.1222,z:-0.673,p:0.5009}
```
