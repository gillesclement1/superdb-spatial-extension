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

## At a Glance

| | |
|---|---|
| Units | `C`, `EC`: no unit; `z_*`: z-scores; `p_*`: p-values, two-sided, and `p_*_greater` one-sided toward positive autocorrelation |
| Edge cases | units without a neighbour: counted in `n_islands`, left out of `n`; all values equal, or fewer than 4 units with a neighbour: an error; weights that sum to 0 or less: refused; a null or NaN value: left out, given back as an error |
| How to read the result | `C` below 1: neighbours resemble each other; above 1: they differ; `z` is positive for positive autocorrelation.  C is more sensitive than Moran's I to differences between close neighbours |
| Related | [geo_moran, geo_lisa](geo_moran.md), [geo_weights_*](geo_weights.md), [Spatial Autocorrelation](../statistiques/autocorrelation.md) |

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

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

Geary's C looks at differences between neighbours rather than products of deviations: it is more sensitive to
local contrasts.  C below 1 (`EC`) means similar neighbours, above 1 dissimilar ones: the opposite direction of
Moran's I.

Sixteen municipalities of the Beauce, drawn as squares of 0.1° in a 4 × 4 grid (numbered from the south-west), with
a made-up population and number of contaminated sites.  The rate of sites per 1,000 people is high in the north-west
corner (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce, Saint-Frédéric):

```mdtest-input munis.json
{"id":1,"name":"Saint-Georges","pop":32000,"sites":32,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.1],[-70.9,46.1],[-70.9,46.2],[-71.0,46.2],[-71.0,46.1]]]}}
{"id":2,"name":"Saint-Benoît-Labre","pop":1800,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.1],[-70.8,46.1],[-70.8,46.2],[-70.9,46.2],[-70.9,46.1]]]}}
{"id":3,"name":"Saint-Théophile","pop":700,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.1],[-70.7,46.1],[-70.7,46.2],[-70.8,46.2],[-70.8,46.1]]]}}
{"id":4,"name":"Saint-Gédéon-de-Beauce","pop":2300,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.1],[-70.6,46.1],[-70.6,46.2],[-70.7,46.2],[-70.7,46.1]]]}}
{"id":5,"name":"Beauceville","pop":10000,"sites":11,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.2],[-70.9,46.2],[-70.9,46.3],[-71.0,46.3],[-71.0,46.2]]]}}
{"id":6,"name":"Saint-Odilon-de-Cranbourne","pop":1500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.2],[-70.8,46.2],[-70.8,46.3],[-70.9,46.3],[-70.9,46.2]]]}}
{"id":7,"name":"Saint-Côme–Linière","pop":3200,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.2],[-70.7,46.2],[-70.7,46.3],[-70.8,46.3],[-70.8,46.2]]]}}
{"id":8,"name":"Saint-Martin","pop":2500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.2],[-70.6,46.2],[-70.6,46.3],[-70.7,46.3],[-70.7,46.2]]]}}
{"id":9,"name":"Saint-Joseph-de-Beauce","pop":4800,"sites":15,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.3],[-70.9,46.3],[-70.9,46.4],[-71.0,46.4],[-71.0,46.3]]]}}
{"id":10,"name":"Saint-Frédéric","pop":1000,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.3],[-70.8,46.3],[-70.8,46.4],[-70.9,46.4],[-70.9,46.3]]]}}
{"id":11,"name":"Tring-Jonction","pop":1400,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.3],[-70.7,46.3],[-70.7,46.4],[-70.8,46.4],[-70.8,46.3]]]}}
{"id":12,"name":"Saint-Évariste-de-Forsyth","pop":1900,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.3],[-70.6,46.3],[-70.6,46.4],[-70.7,46.4],[-70.7,46.3]]]}}
{"id":13,"name":"Sainte-Marie","pop":13000,"sites":49,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.4],[-70.9,46.4],[-70.9,46.5],[-71.0,46.5],[-71.0,46.4]]]}}
{"id":14,"name":"Vallée-Jonction","pop":1900,"sites":6,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.4],[-70.8,46.4],[-70.8,46.5],[-70.9,46.5],[-70.9,46.4]]]}}
{"id":15,"name":"Saint-Elzéar","pop":2400,"sites":4,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.4],[-70.7,46.4],[-70.7,46.5],[-70.8,46.5],[-70.8,46.4]]]}}
{"id":16,"name":"Lac-Poulin","pop":600,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.4],[-70.6,46.4],[-70.6,46.5],[-70.7,46.5],[-70.7,46.4]]]}}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby id munis
super db -attach ~/lake load -q -use munis ~/munis.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from munis | values {id, geometry} | geo_weights_contig 'mq', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'mq' | geo_weights_row | values {...this, wid:'mq_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'mq_w' | count()"
```
```mdtest-output
84
```

`mq` holds the neighbours by queen contiguity (weights 1), `mq_w` the same standardised by row.

---

**Do neighbouring municipalities have similar rates of contaminated sites?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from munis | values {id, v:1000.0 * sites / pop} | geo_geary 'mq_w' | values {n, C:round(C * 1000) / 1000, EC, z:round(z_rand * 100) / 100, p:round(p_rand * 1e4) / 1e4}"
```
```mdtest-output
{n:16,C:0.353,EC:1.,z:4.82,p:0.}
```

C = 0.35 is well below 1: neighbours resemble each other, as Moran's I said.
