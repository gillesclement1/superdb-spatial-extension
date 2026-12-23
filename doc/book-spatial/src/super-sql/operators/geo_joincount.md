# geo_joincount

*Operator*

Join counts: do units of the same category touch each other more than chance would have them

## Synopsis

```
geo_joincount <wid>
```
```
input:   {id: any, v: string | number | bool}
output:  {v, n_v, jc, E, V, z, p_greater, p}       (one row per category)
```

Library: `geo-autocorr.spq` (with `geo-types.spq`, `geo.spq`, `geo-knn.spq` and `geo-stats.spq`).  Equivalent in R:
`spdep::joincount.test(factor(v), listw, zero.policy = TRUE)` (nonfree sampling).  No equivalent in PostGIS.

## Description

For a categorical value (a land use, a party in the lead, above or below a threshold), the join count of a category
is the sum of the weights between units that both have it, halved: `jc = ½ Σ w_ij 1(v_i = v_j = k)`, the number of
shared borders with binary weights.  Its expectation `E` and variance `V` are those of randomly placed categories
with the same counts (nonfree sampling, without replacement), from spdep's formulas; `z = (jc - E) / sqrt(V)`,
`p_greater` the one-sided p-value toward clustering (spdep's default), `p` two-sided.

`n_v` counts the units of the category among all the rows; as spdep, the n of the formulas counts only the units
with a neighbour (`adjust.n`), and a category of a single unit has `jc` 0.  The categories are compared as values:
`"a"` and `"A"` differ, `1` and `1.0` too (their types differ); NaN, null and records are errors.  Use binary weights
(`geo_weights_contig`) for the classical counts; standardised weights give a weighted count.  On the 1,281
municipalities of Québec in three classes: 0.02 s, the same numbers as R.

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

Three classes of the values: low (up to 3), middle, high (8 and more), on the binary weights.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from quartiers | values {id, v:v >= 8.0 ? 'high' : v > 3.0 ? 'middle' : 'low'} | geo_joincount 'reine' | values {v, n_v, jc, E:round(E * 1e4) / 1e4, z:round(z * 1e3) / 1e3, p_greater:round(p_greater * 1e4) / 1e4}"
```
```mdtest-output
{v:"high",n_v:3,jc:3.,E:1.6667,z:1.497,p_greater:0.0672}
{v:"low",n_v:3,jc:3.,E:1.6667,z:1.497,p_greater:0.0672}
{v:"middle",n_v:3,jc:2.,E:1.6667,z:0.374,p_greater:0.3541}
```
