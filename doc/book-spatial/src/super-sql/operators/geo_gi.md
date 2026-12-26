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

## At a Glance

| | |
|---|---|
| Units | `g`: a share of the total of the values, no unit; `z`: a z-score; `p`: two-sided p-value |
| Edge cases | `z` and `p` null when the variance is 0: an island for `geo_gi`; for `geo_gi_star`, a unit whose neighbours are all the units; values all equal; a null or NaN value: left out, given back as an error, but still counted in its neighbours' row sums |
| Limitations | the values should be positive counts or amounts: G is a share of their total |
| How to read the result | a positive `z` is a hot spot (high values around the unit), a negative one a cold spot |
| Related | [geo_weights_self](geo_weights.md) for `geo_gi_star` on standardised weights, [geo_emerging_hotspots](geo_emerging_hotspots.md), [Hot Spots and Rates](../statistiques/hotspots.md) |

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

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of Montréal in hexagons of 1 km²: a band of hot spots of contaminated sites at 99 % runs from the Sud-Ouest through the city centre to Rosemont and Hochelaga, with a few smaller hot spots elsewhere; cold spots at 90 to 95 % cover the West Island](../../images/map-gi-contaminated-sites.svg)

> Data: *Répertoire des terrains contaminés (GTC)*, Ministère de l'Environnement, de la Lutte contre les changements
> climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (Government of Québec), via Données Québec,
> licensed under CC BY 4.0 (<https://creativecommons.org/licenses/by/4.0/>). Accessed 2026-12-25. Changes: site
> locations binned into 1 km hexagons; Getis-Ord Gi* statistic computed. The registry compiles cases brought to the
> Ministry's attention and is not an exhaustive inventory. This map is not endorsed by the Government of Québec.<br>
> Basemap: Ville de Montréal open data — *Limites administratives de l'agglomération de Montréal (arrondissements et
> villes liées)* and *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0
> (<https://creativecommons.org/licenses/by/4.0/>), accessed 2026-12-25; modified for display; not endorsed by the
> Ville de Montréal.

The contaminated sites gather in a band of old industrial districts, from the Sud-Ouest and the Lachine Canal through
the city centre to Rosemont and Hochelaga; the West Island, mostly residential, is a cold spot.

**How the map is made.**  Only the coordinates of the registry are read, and binned into hexagons of 1 km² with
[geo_hex_cell](geo_hex.md); the counts are in
[data/gtc](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/gtc) of the repository.  The
hexagons are those whose centre is on land ([geo_scan](geo_scan.md) of the land of Montréal on the grid of geo_hex),
with 0 where no site falls; the weights are the six neighbours of each hexagon
([geo_weights_contig](geo_weights.md)), and Gi* includes the hexagon.  The script
[gi.sh](../../scripts/maps/gi.sh) draws the map from the data, in SuperSQL only: the geometries go to SVG with
`st_assvg` ([fetch.sh](../../scripts/maps/fetch.sh) downloads the sources and rebuilds the data).

The same steps on 30 hexagons of the map, around its strongest hot spot (`id` numbers them, `c` and `r` are
the column and row of geo_hex_cell, `n` the number of sites).  The example also reads `geo-rel.spq`, `st.spq`, `st-extra.spq` and
`geo-hex.spq`:

```mdtest-input hexmtl.json
{"id":1,"c":-373,"r":191,"n":7}
{"id":2,"c":-373,"r":192,"n":6}
{"id":3,"c":-373,"r":193,"n":4}
{"id":4,"c":-373,"r":194,"n":1}
{"id":5,"c":-373,"r":195,"n":8}
{"id":6,"c":-372,"r":191,"n":5}
{"id":7,"c":-372,"r":192,"n":2}
{"id":8,"c":-372,"r":193,"n":1}
{"id":9,"c":-372,"r":194,"n":2}
{"id":10,"c":-372,"r":195,"n":0}
{"id":11,"c":-371,"r":191,"n":21}
{"id":12,"c":-371,"r":192,"n":8}
{"id":13,"c":-371,"r":193,"n":7}
{"id":14,"c":-371,"r":194,"n":0}
{"id":15,"c":-371,"r":195,"n":1}
{"id":16,"c":-370,"r":191,"n":5}
{"id":17,"c":-370,"r":192,"n":21}
{"id":18,"c":-370,"r":193,"n":12}
{"id":19,"c":-370,"r":194,"n":7}
{"id":20,"c":-370,"r":195,"n":11}
{"id":21,"c":-369,"r":191,"n":10}
{"id":22,"c":-369,"r":192,"n":24}
{"id":23,"c":-369,"r":193,"n":26}
{"id":24,"c":-369,"r":194,"n":23}
{"id":25,"c":-369,"r":195,"n":11}
{"id":26,"c":-368,"r":192,"n":12}
{"id":27,"c":-368,"r":193,"n":5}
{"id":28,"c":-368,"r":194,"n":34}
{"id":29,"c":-367,"r":192,"n":3}
{"id":30,"c":-367,"r":194,"n":0}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby c hexmtl
super db -attach ~/lake load -q -use hexmtl ~/hexmtl.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -o /dev/null -c "from hexmtl | values {id, geometry:geo_hex_polygon(c, r, 1.0)} | geo_weights_contig 'hexmtl', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from hexmtl | values {id, v:n} | geo_gi_star 'hexmtl'
  | values {id, v, z:round(z * 100) / 100, spot:z >= 1.96 ? 'hot' : z <= -1.96 ? 'cold' : 'none'}
  | where spot != 'none' | sort -r z"
```
```mdtest-output
{id:23,v:26.,z:3.45,spot:"hot"}
{id:24,v:23.,z:2.87,spot:"hot"}
{id:18,v:12.,z:2.68,spot:"hot"}
{id:25,v:11.,z:2.53,spot:"hot"}
{id:28,v:34.,z:2.23,spot:"hot"}
{id:22,v:24.,z:2.19,spot:"hot"}
{id:8,v:1.,z:-1.96,spot:"cold"}
{id:3,v:4.,z:-2.01,spot:"cold"}
{id:14,v:0.,z:-2.25,spot:"cold"}
{id:9,v:2.,z:-2.35,spot:"cold"}
```

On 30 hexagons, Gi* compares each one with the mean of these 30 only: the hexagons of the hot spot stand out, and
those of its western edge, which are cold here, are average for the whole island.

---

Use Gi* to map hot and cold spots: a unit whose neighbourhood, itself included, holds more than its share of the
total.  Read `z`: above 1.96 a hot spot at the 5 % level, below -1.96 a cold spot.  Gi (without the unit) asks
instead whether the surroundings of a unit are high, whatever the unit itself.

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

**Hot spots of contaminated sites.**  Gi* of the rate on the binary weights `mq`, the significant units only:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_gi_star 'mq'
  | where abs(z) > 1.96
  | join (from munis) as {g, m} on g.id == m.id
  | values {name:m.name, z:round(g.z * 100) / 100, spot:g.z > 0 ? 'hot' : 'cold'} | sort -r z"
```
```mdtest-output
{name:"Sainte-Marie",z:3.65,spot:"hot"}
{name:"Vallée-Jonction",z:3.12,spot:"hot"}
{name:"Saint-Joseph-de-Beauce",z:2.78,spot:"hot"}
{name:"Saint-Frédéric",z:2.21,spot:"hot"}
{name:"Saint-Théophile",z:-2.14,spot:"cold"}
```

The four municipalities of the north-west corner form the hot spot.  Saint-Théophile (3), in the south, is a cold
spot: its neighbourhood holds less than its share.

---

**Classify every municipality for a map**, with the usual three levels of confidence:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_gi_star 'mq'
  | values {id, class:z > 2.58 ? 'hot 99 %' : z > 1.96 ? 'hot 95 %' : z > 1.65 ? 'hot 90 %' : z < -1.96 ? 'cold 95 %' : 'none'}
  | aggregate ids:=collect(id) by class | sort class"
```
```mdtest-output
{class:"cold 95 %",ids:[3]}
{class:"hot 95 %",ids:[10]}
{class:"hot 99 %",ids:[9,13,14]}
{class:"none",ids:[1,2,4,5,6,7,8,11,12,15,16]}
```

---

**Are the surroundings of a municipality high?**  Gi leaves the unit out, and says whether the neighbours of
Saint-Frédéric (10) and of Saint-Théophile (3) are high, whatever their own rate:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_gi 'mq_w'
  | where id in [10, 3] | values {id, z:round(z * 100) / 100}"
```
```mdtest-output
{id:3,z:-2.11}
{id:10,z:2.01}
```

The neighbours of Saint-Frédéric are high (z 2.01), those of Saint-Théophile low (z -2.11).
