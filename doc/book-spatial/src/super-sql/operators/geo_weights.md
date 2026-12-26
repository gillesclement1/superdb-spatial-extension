# geo_weights_*, geo_spatial_lag

*Operators*

Spatial weights: which units are neighbours, with what weight, kept in a table; and the spatial lag

## Synopsis

```
geo_weights_contig <wid>, <queen>
geo_weights_knn <wid>, <layer>, <k>
geo_weights_dist <wid>, <layer>, <d1>, <d2>, <alpha>
geo_weights_self <wid>
geo_weights_row
geo_spatial_lag <wid>
```
```
geo_weights_contig   input:  {id: any, geometry: Polygon | MultiPolygon}
geo_weights_knn      input:  {pid: any, lon: float64, lat: float64}     (points of the layer, prepared by geo_prepare_knn)
geo_weights_dist     input:  {pid: any, lon: float64, lat: float64}     (the same)
geo_weights_self     input:  {id: any}
                     output: {wid: string, i, j, w: float64}            (to load into geo_weights)
geo_weights_row      input:  {wid, i, j, w}  output: {wid, i, j, w}     (w divided by the sum of its row)
geo_spatial_lag      input:  {id: any, v: number}  output: {id, v: float64, lag: float64, nn: int64}
```

Library: `geo-stats.spq` (with `geo-types.spq`, `geo.spq` and `geo-knn.spq`).  Equivalents in R: `spdep::poly2nb`,
`knearneigh` + `knn2nb`, `dnearneigh`, `include.self`, `nb2listw` (styles `"B"` and `"W"`),
`nb2listwdist` (type `"idw"`), `lag.listw`.  No equivalent in PostGIS (a self-join with `ST_Touches` or
`ST_DWithin` gives the pairs, nothing more).

## At a Glance

| | |
|---|---|
| Units | `w`: 1 (binary), or `d^-alpha` with `d` in metres; `<d1>`, `<d2>`: metres; `lag`: the units of `v`; `nn`: a count |
| Coordinate assumption | longitude and latitude: `geo_weights_contig` compares vertices on a grid of 1e-7 degree, `geo_weights_knn` and `geo_weights_dist` measure geodesic distances on the ellipsoid |
| Edge cases | a unit without a row is an island (`lag` 0, `nn` 0); two points at the same place with `<alpha>` above 0: an error row (an infinite weight); a row whose weights sum to 0 keeps weights 0; a null value given to `geo_spatial_lag`: left out, given back as an error |
| Limitations | `<k>` from 1 to 100, and the k nearest relation is not symmetric; polygons that touch along an edge without sharing its vertices are not neighbours; ties at the k-th distance are broken differently from spdep; with `geo_weights_dist`, the number of pairs grows as the square of the distance |
| How to read the result | with row-standardised weights, `lag` is the mean of the neighbours' values; the statistics use the weights as stored, so build and standardise them on the units analysed |
| Related | [Spatial Weights](../statistiques/weights.md), [geo_knn](geo_knn.md), [geo_moran, geo_lisa](geo_moran.md) |

## Description

The weights live in one table, `geo_weights`, shared by every matrix of the database and sorted by `wid`:

```
super db create -orderby wid geo_weights
```

Each row `{wid, i, j, w}` says that `j` is a neighbour of `i` with weight `w` in the matrix named `wid`.  The
operators write rows to load (`| load geo_weights`), in the order of `i` and `j`; build a matrix once and use it in
every statistic.  A unit without a row is an island.  Delete a matrix with `super db delete -where "wid == '…'"`,
or give the new one another name.

**`geo_weights_contig <wid>, <queen>`**: polygons that share at least one vertex (`<queen>` true) or at least two
(`<queen>` false, "rook"), vertices compared on the extension's grid of 1e-7 degree.  This is spdep's
`poly2nb`, which compares vertices too (with a snap of 9e-8 degree for geographic coordinates): two polygons that
touch along an edge without sharing its vertices are not neighbours, in either.  Layers whose shared boundaries are
the same lines (municipalities, census areas) have shared vertices.  Weights 1.

**`geo_weights_knn <wid>, <layer>, <k>`**: the `<k>` nearest other points of the layer (1 ≤ k ≤ 100), from
[geo_knn_others](geo_knn.md), weights 1.  The relation is not symmetric.  spdep measures great-circle distances
(`longlat = TRUE`), the extension geodesic ones on the ellipsoid: two neighbours at nearly the same distance (a few
millimetres apart) can swap ranks, and the k-th one then differs.  On a regular grid, several neighbours are at
exactly the same distance: which of them is the k-th is a tie that spdep and the extension break differently.

**`geo_weights_dist <wid>, <layer>, <d1>, <d2>, <alpha>`**: the other points of the layer at a geodesic distance
between `<d1>` and `<d2>` metres, bounds included (`dnearneigh(…, d1, d2)` in kilometres, `bounds = c("GE",
"LE")`).  `<alpha>` 0 gives weights 1; above 0, the inverse distance `d^-alpha` with `d` in metres (two points at
the same place then give an error row: an infinite weight).  spdep's `nb2listwdist(…, type = "idw", longlat =
TRUE)` measures in kilometres: its weights are 1000^alpha times these, and the same once standardised by row.  The number of pairs grows as the square of the distance in dense
areas: 2.2 million pairs for the 3,617 schools of Québec at 50 km (5 s, 0.8 GB).

**`geo_weights_self <wid>`**: rows `{id}` give each id as its own neighbour (`include.self`), weight 1, to load
with a matrix before [geo_gi_star](geo_gi.md) with standardised weights.

**`geo_weights_row`**: each weight divided by the sum of the weights of its row (style `"W"`); a row that sums to
0 keeps weights 0.  Rename the result (`values {...this, wid:'…'}`) before loading it.  The statistics use the
weights as stored: when a statistic runs on part of the units, the pairs to the others are left out and the rows no
longer sum to 1 (R would standardise the subset again): build and standardise the matrix on the units analysed,
after leaving out the units without a value.

**`geo_spatial_lag <wid>`**: for each row `{id, v}`, `lag` the sum of `w × v` over its neighbours among the
rows, `nn` their number (0 and 0 for an island, as `lag.listw(…, zero.policy = TRUE)`).  With row-standardised
weights, the lag is the mean of the neighbours.  A null value is left out and given back as an error.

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

Nine districts in a 3 × 3 grid: the number of neighbours of each, queen and rook:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers" "key geo_knn_points" "key geo_knn_counts"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'tour', false | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | aggregate n:=count() by wid, i | aggregate ns:=collect(n) by wid | sort wid"
```
```mdtest-output
{wid:"reine",ns:[3,5,3,5,8,5,3,5,3]}
{wid:"tour",ns:[2,3,2,3,4,3,2,3,2]}
```

A corner district has 3 queen neighbours but 2 rook ones; the centre 8 and 4.

---

Standardised by row, then the spatial lag of the value, the mean of the neighbours' values:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'tour' | geo_weights_row | values {...this, wid:'tour_w'} | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_spatial_lag 'tour_w' | where id <= 3"
```
```mdtest-output
{id:1,v:2.,lag:3.,nn:2}
{id:2,v:3.,lag:3.6666666666666665,nn:3}
{id:3,v:4.,lag:5.5,nn:2}
```

District 1 (value 2) has the rook neighbours 2 and 4, both of value 3: its lag is 3.

---

Weights between points: the centres of the districts as a layer, then the neighbours within 1 200 m, weighted by the
inverse of the distance:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from quartiers | values {layer:'centres', tid:id, lon:geometry.coordinates[0][0][0] + 0.005, lat:geometry.coordinates[0][0][1] + 0.005} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | where id == 1 | values {pid:id, lon:geometry.coordinates[0][0][0] + 0.005, lat:geometry.coordinates[0][0][1] + 0.005} | geo_weights_dist 'd1200', 'centres', 0.0, 1200.0, 1.0 | values {i, j, w:round(w * 1e6) / 1e6}"
```
```mdtest-output
{i:1,j:2,w:0.00131}
{i:1,j:4,w:0.0009}
```

The centres are 763 m apart east-west and 1 112 m north-south at this latitude; the diagonal, 1 348 m, is beyond
1 200 m.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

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

Load them and build the two matrices that the pages of statistics use:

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

**Which municipalities border Sainte-Marie (13)?**  The rows of the matrix, joined to the names:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from geo_weights | where wid == 'mq' and i == 13
  | join (from munis) as {w, m} on w.j == m.id | values m.name | sort this"
```
```mdtest-output
"Saint-Frédéric"
"Saint-Joseph-de-Beauce"
"Vallée-Jonction"
```

---

**Is a municipality above or below its neighbours?**  `geo_spatial_lag` on the standardised weights gives the mean rate of the neighbours, next to the rate of the municipality:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_spatial_lag 'mq_w'
  | where id in [1, 13] | values {id, rate:round(v * 100) / 100, neighbours:round(lag * 100) / 100, nn}"
```
```mdtest-output
{id:1,rate:1.,neighbours:1.,nn:3}
{id:13,rate:3.77,neighbours:3.09,nn:3}
```

Sainte-Marie (13) and its neighbours are all high; Saint-Georges (1) is close to its neighbours.  The lag is the "neighbours" column of a Moran scatter plot ([geo_moran, geo_lisa](geo_moran.md)).

---

**Rook or queen?**  With rook contiguity (`false`), squares that meet only at a corner are not neighbours: the centre municipalities have 4 neighbours instead of 8.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, geometry} | geo_weights_contig 'mr', false
  | aggregate nn:=count() by i | aggregate municipalities:=count() by nn | sort nn"
```
```mdtest-output
{nn:2,municipalities:4}
{nn:3,municipalities:8}
{nn:4,municipalities:4}
```

---

**The 3 nearest weather stations of each station.**  Points use `geo_weights_knn` on a layer prepared for [geo_knn](geo_knn.md); here a station at the centre of each municipality:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from munis | values {layer:'stations', tid:id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | where id == 6 | values {pid:id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05}
  | geo_weights_knn 'k3', 'stations', 3 | values j | sort this"
```
```mdtest-output
2
5
7
```

Stations 5 and 7 are 7.7 km away, stations 2 and 10 both 11.1 km: the third is a tie, broken here in favour of 2.  The relation is not symmetric: a station can be among the 3 nearest of another without the reverse.

---

**Every station within 12 km, weighted by inverse distance**, the usual matrix for values measured at points (rainfall, temperature):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | where id == 6 | values {pid:id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05}
  | geo_weights_dist 'd12', 'stations', 0.0, 12000.0, 1.0 | values {j, w:round(w * 1e7) / 1e7}"
```
```mdtest-output
{j:2,w:9e-05}
{j:5,w:0.0001297}
{j:7,w:0.0001297}
{j:10,w:9e-05}
```

Station 6 is 7.7 km from its eastern and western neighbours and 11.1 km from those north and south: the diagonals, at 13.5 km, are beyond 12 km.  A weight of 1 / d gives the nearest ones more weight.

---

**A matrix that counts each unit with its neighbours**, for [geo_gi_star](geo_gi.md) on standardised weights: `geo_weights_self` adds the pairs `(i, i)` before `geo_weights_row`.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "
  fork
    (from munis | values {id} | geo_weights_self 'mq_self')
    (from geo_weights | where wid == 'mq' | values {...this, wid:'mq_self'})
  | geo_weights_row | values {...this, wid:'mq_self_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'mq_self_w' and i == 1 | values {j, w:round(w * 1000) / 1000} | sort j"
```
```mdtest-output
{j:1,w:0.25}
{j:2,w:0.25}
{j:5,w:0.25}
{j:6,w:0.25}
```

Saint-Georges (1), in a corner, has three neighbours and itself: four weights of 0.25.
