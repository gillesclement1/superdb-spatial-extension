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

## At a Glance

| | |
|---|---|
| Units | `jc`, `E`: a sum of weights, the number of shared borders with binary weights; `z`: a z-score; `p_greater`: one-sided toward clustering, `p`: two-sided |
| Edge cases | a category of a single unit: `jc` 0; NaN, null and records: errors; `"a"` and `"A"` are two categories, `1` and `1.0` too |
| Limitations | use binary weights (`geo_weights_contig`) for the classical counts: standardised weights give a weighted count |
| How to read the result | a positive `z` with a small `p_greater`: units of that category touch each other more than randomly placed categories with the same counts would |
| Related | [geo_weights_*](geo_weights.md), [geo_moran, geo_lisa](geo_moran.md) for a numeric value, [Spatial Autocorrelation](../statistiques/autocorrelation.md) |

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

To sum up a category given as a boolean (above or below a threshold, say) over rows, use the aggregates `or()` and
`and()`, which give `true` when some (or every) value is: `max()` and `min()` of booleans give `null`, as in SuperDB's
Go version, where they take only numbers and strings (PostgreSQL rejects them; `bool_or` and `bool_and` are its
equivalents).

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

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of Québec City and Lévis by dissemination area, coloured by national quintile of material deprivation, 2021: the most deprived quintile clusters in Saint-Roch, Saint-Sauveur, Limoilou and Vanier; its 65 areas share 34 borders where chance would give 9.6](../../images/maps/deprivation-joincount-quebec.svg)

<small>Institut national de santé publique du Québec (INSPQ). Material and social deprivation index compiled by the Bureau d'information et d'études en santé des populations (BIESP) from 2021 Canadian Census data. Retrieved from Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Derived from Statistics Canada data; not endorsed by INSPQ or Statistics Canada. Accessed 2026-12-25. Modified: national quintiles only; boundaries simplified (30 m).</small><br>
<small>Adapted from Statistics Canada, 2021 Census Boundary Files (92-160-X), reference date 2021. This does not constitute an endorsement by Statistics Canada of this product. Contains information licensed under the Open Government Licence – Canada (https://open.canada.ca/en/open-government-licence-canada).</small>

Do the most deprived neighbourhoods of the census metropolitan area of Québec touch each other more than chance
would have them?  The 65 dissemination areas of the most materially deprived quintile (national version of the
index) share 34 borders, where 9.6 are expected if the quintiles were placed at random: z = 7.9.  They form a few
blocks of the lower town and of Vanier rather than spots scattered over the city.  The social dimension clusters
even more (303 areas, z = 15).  Whether the two dimensions go together from one neighbourhood to the next is a
question for [geo_lee](geo_lee.md).  The test of the map, on the extract of `data/` (all 1,317 areas of the
metropolitan area, queen contiguity; the 69 areas without data left out of the test):

```mdtest-command dir=lib
super -o ~/da.bsup -c "values {id:fid, mat, soc, geometry}" ../../../../data/inspq/quebec-cma.jsonl
super db init -q ~/dlake
for t in "wid geo_weights" "id da"; do super db -attach ~/dlake create -q -orderby $t; done
super db -attach ~/dlake load -q -use da ~/da.bsup
super db -attach ~/dlake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from da | values {id, geometry} | geo_weights_contig 'q', true | load geo_weights"
super db -attach ~/dlake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "
  from da | where mat > 0 | values {id, v:mat == 5 ? 'Q5' : 'other'} | geo_joincount 'q'
  | values {dim:'material', v, n_v, jc, E:round(E * 10) / 10, z:round(z * 100) / 100}"
super db -attach ~/dlake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "
  from da | where soc > 0 | values {id, v:soc == 5 ? 'Q5' : 'other'} | geo_joincount 'q'
  | values {dim:'social', v, n_v, jc, E:round(E * 10) / 10, z:round(z * 100) / 100}"
```
```mdtest-output
{dim:"material",v:"Q5",n_v:65,jc:34.,E:9.6,z:7.95}
{dim:"material",v:"other",n_v:1183,jc:3278.,E:3217.6,z:3.46}
{dim:"social",v:"Q5",n_v:303,jc:419.,E:210.6,z:15.03}
{dim:"social",v:"other",n_v:945,jc:2295.,E:2052.7,z:8.44}
```

The index ranks areas, not people: a deprived area holds people of every condition, and the test says where the
ranks cluster, nothing about anyone in them.  The map is drawn by
[`scripts/maps/joincount-deprivation.sh`](../../scripts/maps/joincount-deprivation.sh) (`sh
doc/book-spatial/src/scripts/maps/joincount-deprivation.sh data map.svg` at the root of the repository), from the
extract that [`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) writes to `data/`.

Use join counts for categories rather than numbers: is a category next to itself more often than chance would
have it?  `jc` counts the pairs of neighbours that share the category, `E` its expectation; a large `z` (small
`p_greater`) means the category clusters.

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

**Do municipalities with a high rate (2 or more per 1,000) touch each other?**  On the binary weights `mq`:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-autocorr.spq -s -c "from munis | values {id, v:1000.0 * sites / pop >= 2.0 ? 'high' : 'low'} | geo_joincount 'mq' | values {v, n_v, jc, E:round(E * 100) / 100, z:round(z * 100) / 100, p_greater:round(p_greater * 1e4) / 1e4}"
```
```mdtest-output
{v:"high",n_v:4,jc:6.,E:2.1,z:3.39,p_greater:0.0004}
{v:"low",n_v:12,jc:27.,E:23.1,z:1.46,p_greater:0.0724}
```

The four "high" municipalities share more borders than chance would give them.  The same test fits any category of a map: in or out of the agricultural zone, an MRC that has a protected area or not.
