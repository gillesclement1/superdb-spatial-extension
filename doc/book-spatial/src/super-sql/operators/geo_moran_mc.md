# geo_moran_mc, geo_lisa_perm

*Operators*

Moran's I and the local Moran with p-values from permutations instead of the normal approximation

## Synopsis

```
geo_moran_mc <wid>, <nsim>, <seed>
geo_lisa_perm <wid>, <nsim>, <seed>
```
```
input:          {id: any, v: number}
geo_moran_mc:   {n, nsim, seed, I, rank, p_greater, p_less, p_two_sided, mean, var}             (one row)
geo_lisa_perm:  {id, v, ii, e_ii, var_ii, z, p, p_sim, p_folded, skewness, kurtosis, quadrant}  (one row per id)
```

Library: `geo-perm.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`
and `geo-points.spq`); the weights `<wid>` are in the table `geo_weights` ([geo_weights_*](geo_weights.md)).
Equivalents in R: `spdep::moran.mc(x, listw, nsim, zero.policy = TRUE, alternative)` and
`spdep::localmoran_perm(x, listw, nsim, zero.policy = TRUE)`.  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `I`, `ii`: no unit; `z`: a z-score; `p_*`, `p`: p-values; `rank`: from 1 to `nsim + 1` |
| Edge cases | an island has no simulation: its columns are null; all values equal: an error; weights that sum to 0 or less: refused by `geo_moran_mc`; a unit that is its own neighbour: refused by `geo_lisa_perm` |
| Limitations | `nsim` from 1 to 9,999, `seed` an integer from 1; `geo_lisa_perm` refuses more than 500,000,000 draws (units × `nsim` × the largest number of neighbours); the p-values differ from R's by the Monte Carlo error, about `sqrt(p (1 - p) / nsim)` |
| How to read the result | a p-value of 0 is not a certainty: read it as p < 1 / (nsim + 1).  The same seed gives the same p-values: record it with the result |
| Related | [geo_moran, geo_lisa](geo_moran.md), [geo_emerging_hotspots](geo_emerging_hotspots.md), [Spatial Autocorrelation](../statistiques/autocorrelation.md) |

## Description

The p-values of [geo_moran and geo_lisa](geo_moran.md) assume that the statistic follows a normal distribution,
which is poor for few units or skewed values.  A permutation test makes no such assumption: it places the values
at random on the units `nsim` times, computes the statistic each time, and counts how often chance did as well as
the observed arrangement.

**`geo_moran_mc`** gives Moran's I (as `geo_moran`), its rank among the `nsim` simulated values and itself (ties
share their mean rank, as R's `rank`), and the three p-values of `moran.mc`: `p_greater = (nsim + 2 - rank) /
(nsim + 1)` (more autocorrelation than chance, R's default), `p_less = 1 - p_greater` and `p_two_sided`.  `mean` and
`var` are the mean and variance of the simulated values.  `n` counts the units with a neighbour (spdep's `adjust.n`).
`p_greater` is at least `1 / (nsim + 1)` (999 permutations cannot say less than 0.001), but `p_less` (at rank 1)
and `p_two_sided` (at rank `nsim + 1`) reach 0 exactly, as spdep's formulas do.  **A p-value of 0 is not a
certainty: read it as p < 1 / (nsim + 1).**

**`geo_lisa_perm`** gives, for each unit, the local Moran `ii` and its distribution under conditional permutation:
the value of the unit stays, its neighbours' values are drawn from the other units, `nsim` times (with replacement,
`localmoran_perm`'s default).  `e_ii` and `var_ii` are the mean and variance of the simulated values, `z = (ii -
e_ii) / sqrt(var_ii)` and `p` its two-sided normal p-value; `p_sim` is the two-sided p-value from the rank
(spdep's `Pr(z != E(Ii)) Sim`), `p_folded` the folded one (`Pr(folded) Sim`: the smaller tail, plus one, over `nsim
+ 1`), `skewness` and `kurtosis` those of the simulated values (e1071's type 3, as spdep).  `quadrant` is
`geo_lisa`'s.  An island has no simulation: its columns are null.  `p_folded` is at least `1 / (nsim + 1)`;
`p_sim`, like `p_two_sided` above, is 0 when `ii` is beyond every simulated value (read p < 1 / (nsim + 1)).

**Reproducible.**  The permutations come from the generator of [st_generatepoints](../functions/st_points.md)
(L'Ecuyer 1988, a stream of its own for each seed), not from SuperDB's `random()`: the same seed gives the same
permutations and the same p-values, on any computer and any version of the engine; record the seed with the result.
R uses another generator, so its p-values differ from these by the Monte Carlo error, about `sqrt(p (1 - p) /
nsim)`, not more.  A simulated value equal to the observed one up to rounding (a relative 1e-12) is a tie: the same
values summed in another order can differ in their last bits, and R, which compares exactly, can rank such a tie on
one side.

**Limits.**  `nsim` is an integer from 1 to 9,999, `seed` an integer from 1.  Negative weights are accepted, as
spdep accepts them; `geo_moran_mc` refuses weights that sum to 0 or less (S0 ≤ 0), and in `geo_lisa_perm` a unit
whose weights are all 0 is an island.  `geo_lisa_perm` refuses weights where
a unit is its own neighbour (as spdep: the draws are among the other units).  All equal values (variance 0) are an
error, as for `geo_moran`.  The work grows as units × `nsim` for `geo_moran_mc` (0.3 s for 999 permutations of
1,277 municipalities, 2 s for 9,999) and as units × `nsim` × the largest number of neighbours for `geo_lisa_perm`
(0.8 s and 100 MB for 999, 7 s and 490 MB for 9,999 on the same municipalities; spdep, in C, takes 2.6 s for
9,999).  `geo_lisa_perm` draws about 7 million neighbours a second, and its memory grows with `nsim` (100 MB at
999, 490 MB at 9,999 here): it refuses more than 500,000,000 draws (units × `nsim` × the largest number of
neighbours), with one error, rather than run for more than a minute.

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

The nine districts of [Spatial Statistics](../statistiques/intro.md), with their queen weights standardised by row:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | count() by wid"
```
```mdtest-output
{wid:"reine_w",count:40}
```

---

Moran's I against 999 permutations, seed 1: the observed I is above all of them.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from quartiers | values {id, v} | geo_moran_mc 'reine_w', 999, 1 | values {I:round(I * 1e4) / 1e4, rank, p_greater, mean:round(mean * 1e4) / 1e4}"
```
```mdtest-output
{I:0.3159,rank:1000.,p_greater:0.001,mean:-0.1261}
```

---

The same seed gives the same p-value; another seed, another draw of 999 permutations:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -f line -c "from quartiers | values {id, v:events * 1.0 / pop} | geo_moran_mc 'reine_w', 999, 1 | values f'seed 1: I {round(I * 1e4) / 1e4}, p {p_greater}'"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -f line -c "from quartiers | values {id, v:events * 1.0 / pop} | geo_moran_mc 'reine_w', 999, 1 | values f'seed 1: I {round(I * 1e4) / 1e4}, p {p_greater}'"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -f line -c "from quartiers | values {id, v:events * 1.0 / pop} | geo_moran_mc 'reine_w', 999, 2 | values f'seed 2: I {round(I * 1e4) / 1e4}, p {p_greater}'"
```
```mdtest-output
seed 1: I 0.0559, p 0.111
seed 1: I 0.0559, p 0.111
seed 2: I 0.0559, p 0.145
```

---

The local Moran of three districts, with 999 conditional permutations:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from quartiers | values {id, v} | geo_lisa_perm 'reine_w', 999, 1 | where id in [1, 5, 9] | values {id, ii:round(ii * 1e4) / 1e4, e_ii:round(e_ii * 1e4) / 1e4, p_sim:round(p_sim * 1e4) / 1e4, p_folded, quadrant}"
```
```mdtest-output
{id:1,ii:0.6544,e_ii:-0.1662,p_sim:0.196,p_folded:0.129,quadrant:"LL"}
{id:5,ii:-0.0026,e_ii:-0.0033,p_sim:0.958,p_folded:0.454,quadrant:"LH"}
{id:9,ii:1.0897,e_ii:-0.5802,p_sim:0.046,p_folded:0.035,quadrant:"HH"}
```

District 5 has every other district as a neighbour: its analytic variance is 0 ([geo_lisa](geo_moran.md)), but its
neighbours are drawn with replacement here, so its simulated values vary.

---

The parameters are checked:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from quartiers | values {id, v} | geo_moran_mc 'reine_w', 10000, 1"
```
```mdtest-output
error({message:"geo_moran_mc: NSIM must be an integer between 1 and 9999",on:10000})
```

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

Use the permutation tests when the normal approximation is doubtful: few units, skewed rates.  `p_greater`
is the share of the random placements that give an I at least as high as the one observed; with 999 permutations
its smallest value is 0.001.  The seed makes the result repeatable.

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

**Is the clustering of contaminated sites real?**  Moran's I against 999 random placements of the same rates:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from munis | values {id, v:1000.0 * sites / pop} | geo_moran_mc 'mq_w', 999, 1 | values {I:round(I * 1000) / 1000, rank, p_greater}"
```
```mdtest-output
{I:0.575,rank:1000.,p_greater:0.001}
```

No random placement reaches the observed I: the rates are clustered.

---

**Which local clusters survive the permutations?**  `p_folded` is the permutation p-value of each local I:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-perm.spq -s -c "from munis | values {id, v:1000.0 * sites / pop} | geo_lisa_perm 'mq_w', 999, 1 | where p_folded < 0.05 | values {id, quadrant, p_folded} | sort id"
```
```mdtest-output
{id:3,quadrant:"LL",p_folded:0.011}
{id:9,quadrant:"HH",p_folded:0.026}
{id:13,quadrant:"HH",p_folded:0.011}
{id:14,quadrant:"HH",p_folded:0.013}
```

Saint-Frédéric (10), significant at 0.044 with the analytic test of [geo_lisa](geo_moran.md#common-uses), is
not here: with few units, prefer the permutations.
