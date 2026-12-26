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

## At a Glance

| | |
|---|---|
| Units | `I`, `EI`, `ii`: no unit; `z_*`, `z`: z-scores; `p_*`, `p`: two-sided p-values; `n`, `n_islands`: counts of units |
| Edge cases | units without a neighbour: counted in `n_islands`, left out of `n`; in `geo_lisa`, an island gives `ii` 0 and a null `z` and `p`; all values equal, or fewer than 4 units with a neighbour: an error; a variance of I not above 0: null `z` and `p`; a null or NaN value: left out, given back as an error, but still counted in its neighbours' row sums |
| Limitations | the p-values assume the normal approximation, poor for few units or skewed values, and the local ones are not corrected for the number of tests; the weights are used as stored |
| How to read the result | `I` above `EI`: similar values are neighbours, below: neighbours differ; HH and LL are clusters, HL and LH outliers.  A small p-value says the pattern is unlikely by chance, not that it is strong or matters |
| Related | [geo_moran_mc, geo_lisa_perm](geo_moran_mc.md) for permutation p-values, [geo_geary](geo_geary.md), [Spatial Autocorrelation](../statistiques/autocorrelation.md) |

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

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of six ridings of Québec City by polling section, 2022: clusters of high turnout on election day along the river in Sillery and Sainte-Foy, in Montcalm and in the north of Charlesbourg; clusters of low turnout in Limoilou and Vanier and in a part of Sainte-Foy; most sections not significant](../../images/maps/lisa-turnout-quebec.svg)

<small>Contains open data granted under the Chief Electoral Officer's Open Data User Licence available at http://dgeq.org/en/. The fact of granting the licence in no way implies that the Chief Electoral Officer approves the use made of the open data. Full text of the licence (not a Creative Commons licence): https://dgeq.org/en/licence.html. Accessed 2026-12-25.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

Turnout on election day has a clear pattern in Québec City: Moran's I is 0.31 on the 777 polling sections of six
ridings.  The local Moran finds 64 sections of high turnout among high, along the river in Sillery and Sainte-Foy,
in Montcalm and in the north of Charlesbourg, and 72 of low turnout among low, in Limoilou and Vanier and in a part
of Sainte-Foy.  Only the ballots cast on election day are counted: the advance polls are reported by polling
station, not by section, and they lower the rate of the sections where many electors voted early.  The rate here,
42 % on average, is not the official turnout.

**How the map is made.**  The results by polling station of the general election of 3 October 2022 and the
polling sections of 2022 come from Élections Québec; only the riding, the section, the electors on the list and
the valid and rejected ballots are kept, never a candidate or a party
([data/dgeq](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/dgeq)).  The 89 sections
without a ballot that day (their electors vote at a mobile station, counted elsewhere) are left out.  The
boundaries are generalised, so contiguity would miss neighbours: the weights are the 6 nearest sections
([geo_weights_knn](geo_weights.md) on their centroids), standardised by row.  The p-values are not corrected for the
777 tests.  The script [lisa-turnout.sh](../../scripts/maps/lisa-turnout.sh) draws the map from the data, in
SuperSQL only (`sh doc/book-spatial/src/scripts/maps/lisa-turnout.sh data map.svg` at the root of the
repository); [fetch-stats.sh](../../scripts/maps/fetch-stats.sh) downloads the sources and rebuilds the data.

The same steps on two ridings, Taschereau and Jean-Lesage (codes 730 and 736):

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "key geo_knn_points" "key geo_knn_counts" "wid geo_weights" "id sv"; do super db -attach ~/lake2 create -q -orderby $t; done
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -c "from '../../../../data/dgeq/quebec-sections.jsonl'
  | where riding in [730, 736] and votes > 0
  | values {id:f'{riding}-{section}', v:1.0 * votes / electors, c:st_centroid(geometry).coordinates}" | super db -attach ~/lake2 load -q -use sv -
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from sv | values {layer:'sv', tid:id, lon:c[0], lat:c[1]} | geo_prepare_knn"
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from sv | values {pid:id, lon:c[0], lat:c[1]} | geo_weights_knn 'k6', 'sv', 6 | geo_weights_row | load geo_weights"
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from sv | values {id, v} | geo_moran 'k6' | values {n, I:round(I * 100) / 100, p_rand:p_rand < 0.001}"
super db -attach ~/lake2 -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from sv | values {id, v} | geo_lisa 'k6' | where p < 0.05
  | aggregate sections:=count(), t:=avg(v) by quadrant | values {quadrant, sections, turnout:round(t * 100)} | sort quadrant"
```
```mdtest-output
{n:245,I:0.27,p_rand:true}
{quadrant:"HH",sections:20,turnout:48.}
{quadrant:"HL",sections:3,turnout:44.}
{quadrant:"LL",sections:17,turnout:34.}
```

On these 245 sections alone, 20 form clusters of high turnout (48 % on average) and 17 clusters of low turnout
(34 %).

---

Use `geo_moran` to ask whether a map has a pattern at all; use `geo_lisa` to find where.  A positive I (above
`EI`) means that neighbours have similar values (clusters); near `EI`, no pattern; negative, neighbours differ (a
checkerboard).  Read `p_rand` as the chance of an I at least this far from `EI` if the values were placed at random.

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

**Do contaminated sites cluster?**  Moran's I of the rate of sites per 1,000 people:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_moran 'mq_w'
  | values {n, I:round(I * 1000) / 1000, EI:round(EI * 1000) / 1000, z:round(z_rand * 100) / 100, p_below_0_001:p_rand < 0.001}"
```
```mdtest-output
{n:16,I:0.575,EI:-0.067,z:4.95,p_below_0_001:true}
```

I = 0.58 is far above `EI` = -0.067: municipalities with a high rate are next to each other.

---

**Where are the clusters?**  `geo_lisa` keeps the municipalities whose local I is significant, with their quadrant:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_lisa 'mq_w'
  | where p < 0.05
  | join (from munis) as {l, m} on l.id == m.id
  | values {name:m.name, quadrant:l.quadrant, p:round(l.p * 1000) / 1000} | sort name"
```
```mdtest-output
{name:"Saint-Frédéric",quadrant:"HH",p:0.044}
{name:"Saint-Joseph-de-Beauce",quadrant:"HH",p:0.011}
{name:"Saint-Théophile",quadrant:"LL",p:0.035}
{name:"Sainte-Marie",quadrant:"HH",p:0.}
{name:"Vallée-Jonction",quadrant:"HH",p:0.004}
```

HH: a high rate among high rates, the cluster of the north-west.  LL: a low rate among low rates.  HL and LH mark
outliers, a unit unlike its neighbours; none is significant here.  With 16 tests, a few p below 0.05 can come by chance: confirm with the permutations of [geo_lisa_perm](geo_moran_mc.md).

---

**Map the quadrants.**  Every municipality with its quadrant, significant or not, ready to join to the polygons for
a map in four colours:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_lisa 'mq_w'
  | aggregate ids:=collect(id) by quadrant | sort quadrant"
```
```mdtest-output
{quadrant:"HH",ids:[9,10,13,14]}
{quadrant:"LH",ids:[5,11,15]}
{quadrant:"LL",ids:[1,2,3,4,6,7,8,12,16]}
```
