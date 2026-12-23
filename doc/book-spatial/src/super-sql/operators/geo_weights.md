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
