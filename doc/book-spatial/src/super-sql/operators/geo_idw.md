# geo_idw

*Operator*

Inverse distance weighting: the value at a place from the values of the points around it

## Synopsis

```
geo_idw <p>, <nmax>, <maxdist>
geo_idw_points <epsg>, <p>, <nmax>, <maxdist>
```
```
geo_idw:         {cid: any, tid: any, d: number, v: number}   (a target, a point, their distance, the point's value)
geo_idw_points:  {tid: any, lon: number, lat: number, v: number}   (a point)
                 {cid: any, lon: number, lat: number}              (a target)
output:          {cid, n, pred}                                    (one row per target, in order of cid)
```

Library: `geo-interp.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq` and `geo-pattern.spq`).  Equivalent in R: `gstat::idw(v ~ 1, points, targets, idp = p, nmax,
maxdist)`.  PostGIS interpolates only to a raster (`ST_InterpolateRaster`, with GDAL's `invdist`); here the
targets are any places: centroids of municipalities, hexagons, addresses.

## At a Glance

| | |
|---|---|
| Units | `pred`: the units of `v`; `d` and `<maxdist>`: the caller's unit for `geo_idw`, metres for `geo_idw_points`; `n`: a count of points |
| Coordinate assumption | `geo_idw`: the distances as given (planar in a projection, or geodesic from [geo_knn](geo_knn.md)); `geo_idw_points`: points and targets in longitude and latitude, projected to `<epsg>` in metres, degrees and Web Mercator refused |
| Edge cases | a point at distance 0 gives its value (of several, the smaller `tid`); ties at the `<nmax>`-th distance go to the smaller `tid`; a target with no point used: a null `pred`; with `geo_idw`, a target without any row gives no row; a null, negative or NaN distance, or a value not a number: left out, given back as an error |
| Limitations | more than 20,000,000 pairs is refused, with one error and no prediction (give `<maxdist>`, or lower it) |
| Related | [geo_krige_points](geo_krige.md), [geo_tps_points](geo_tps.md), [Interpolation](../statistiques/interpolation.md) |

## Description

`pred = Σ w_i v_i / Σ w_i`, with `w_i = d_i^-p`: the nearer a point, the more it weighs; `p = 2` is gstat's default,
`p = 0` gives the plain mean.  The weights are computed relative to the nearest point, `(d_min / d_i)^p` (the
same prediction): at most 1, and 1 for the nearest, so that their sum never underflows, whatever `p` and the unit
(with `p = 110` on points 1 km apart, `d^-p` would be 0 for every point).  Only the `<nmax>` nearest points count (null: all), and only those within
`<maxdist>` (null: no limit; a point at exactly `<maxdist>` counts).  A point at distance 0 gives its value; of
several at distance 0, the smaller `tid`.  Ties at the `<nmax>`-th distance go to the smaller `tid`.  `n` is the
number of points used; a target with none gets a null `pred`.

The operator takes the distances as given, so that the caller chooses them: planar in a projection, as gstat
(below), or geodesic, from [geo_knn](geo_knn.md) for the nearest points of a large layer.  A target without any row gives no row.  A null, negative or NaN distance, or a
value that is not a number, is left out and given back as an error.

**geo_idw_points** builds the pairs itself, from the points and the targets: it projects them to `<epsg>` (in
metres, as [geo_kest](geo_kest.md): degrees and Web Mercator are refused), and, with `<maxdist>`, pairs a target only with the points
of the 9 cells around it on a grid of `<maxdist>` metres (a little more: 1 + 1e-9, so that rounding never puts a point at `<maxdist>` two cells away).  The others are beyond `<maxdist>`, so the predictions
are the same, to the bit, as geo_idw's on every pair; every target gets a row, `n` 0 and a null `pred` when no
point is near.

**Size.**  A pair takes about 150 bytes while the targets are gathered: geo_idw refuses more than 20,000,000 pairs
(about 3 GB), with one error and no prediction, and geo_idw_points refuses more than 20,000,000 pairs to examine
(give `<maxdist>`, or lower it).  Measured: 1,281 municipalities (their log density) to 3,617 schools, `nmax` 12,
every prediction within 2e-12 of gstat's (gstat: 0.09 s):

| Pairs | Time | Memory |
|---|---|---|
| a cross join (4.6 million pairs) and geo_idw | 2.9 s | 1.1 GB |
| geo_idw_points, `<maxdist>` 50 km | 0.36 s | 190 MB |
| geo_idw_points, `<maxdist>` 5 km | 0.09 s | 53 MB |

For a large layer without a distance limit, give geo_idw the nearest points from [geo_knn](geo_knn.md).

## Examples

---

```mdtest-input stations.json
{"sid": 1, "lon": -71.18855, "lat": 46.88545, "z": 51.3}
{"sid": 2, "lon": -71.13005, "lat": 46.93058, "z": 17.6}
{"sid": 3, "lon": -71.4855, "lat": 46.81641, "z": 54.5}
{"sid": 4, "lon": -71.04955, "lat": 46.7283, "z": 38.6}
{"sid": 5, "lon": -71.26547, "lat": 46.76164, "z": 44.0}
{"sid": 6, "lon": -71.49344, "lat": 46.75418, "z": 44.2}
{"sid": 7, "lon": -71.36026, "lat": 46.92909, "z": 68.8}
{"sid": 8, "lon": -71.10143, "lat": 46.73469, "z": 46.4}
{"sid": 9, "lon": -71.19127, "lat": 46.73167, "z": 56.2}
{"sid": 10, "lon": -71.39527, "lat": 46.75387, "z": 64.4}
{"sid": 11, "lon": -71.00879, "lat": 46.9181, "z": 31.1}
{"sid": 12, "lon": -71.23039, "lat": 46.86946, "z": 34.1}
{"sid": 13, "lon": -71.39761, "lat": 46.93524, "z": 70.7}
{"sid": 14, "lon": -71.05313, "lat": 46.7747, "z": 64.8}
{"sid": 15, "lon": -71.31941, "lat": 46.74149, "z": 48.7}
{"sid": 16, "lon": -71.34932, "lat": 46.85078, "z": 43.8}
{"sid": 17, "lon": -71.49831, "lat": 46.86948, "z": 50.0}
{"sid": 18, "lon": -71.09074, "lat": 46.82019, "z": 51.2}
{"sid": 19, "lon": -71.3421, "lat": 46.8203, "z": 49.7}
{"sid": 20, "lon": -71.01245, "lat": 46.70572, "z": 66.4}
{"sid": 21, "lon": -71.1251, "lat": 46.91122, "z": 46.0}
{"sid": 22, "lon": -71.31691, "lat": 46.84463, "z": 73.5}
{"sid": 23, "lon": -71.49546, "lat": 46.71168, "z": 59.0}
{"sid": 24, "lon": -71.40174, "lat": 46.88893, "z": 52.8}
{"sid": 25, "lon": -71.03517, "lat": 46.93551, "z": 55.5}
{"sid": 26, "lon": -71.23765, "lat": 46.8939, "z": 50.5}
{"sid": 27, "lon": -71.44597, "lat": 46.8871, "z": 61.3}
{"sid": 28, "lon": -71.48168, "lat": 46.93645, "z": 22.4}
{"sid": 29, "lon": -71.45441, "lat": 46.78519, "z": 15.1}
{"sid": 30, "lon": -71.33002, "lat": 46.93105, "z": 29.7}
{"sid": 31, "lon": -71.22743, "lat": 46.77811, "z": 78.8}
{"sid": 32, "lon": -71.4609, "lat": 46.73722, "z": 54.7}
{"sid": 33, "lon": -71.15541, "lat": 46.94918, "z": 26.6}
{"sid": 34, "lon": -71.00665, "lat": 46.83338, "z": 64.6}
{"sid": 35, "lon": -71.29706, "lat": 46.75933, "z": 23.0}
{"sid": 36, "lon": -71.27217, "lat": 46.80544, "z": 41.5}
{"sid": 37, "lon": -71.47215, "lat": 46.92902, "z": 28.6}
{"sid": 38, "lon": -71.08079, "lat": 46.73264, "z": 44.1}
{"sid": 39, "lon": -71.13417, "lat": 46.93745, "z": 18.9}
{"sid": 40, "lon": -71.44668, "lat": 46.80864, "z": 35.7}
```

```mdtest-input targets.json
{"cid":1,"lon":-71.3,"lat":46.8}
{"cid":2,"lon":-71.1,"lat":46.9}
```

Forty stations near Québec City with a measure `z`, and two places to estimate; every station-place pair, with
planar distances in Quebec Lambert (EPSG:32198), as gstat:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "fork (where has(this, 'sid') | values {k:0, tid:sid, xy:_gp_fwd(32198, lon, lat), v:z}) (where has(this, 'cid') | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) | join as {P, C} on P.k = C.k | values {cid:C.cid, tid:P.tid, v:P.v, d:sqrt(pow(P.xy[0] - C.xy[0], 2.0) + pow(P.xy[1] - C.xy[1], 2.0))} | geo_idw 2.0, null, null | values {cid, n, pred:round(pred * 1e5) / 1e5}" ~/stations.json ~/targets.json
```
```mdtest-output
{cid:1,n:40,pred:46.31542}
{cid:2,n:40,pred:40.44926}
```

gstat gives the same: `idw(z ~ 1, s, t, idp = 2)`, 46.31542 and 40.44926.

---

The five nearest stations only, and those within 3 km: 

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "fork (where has(this, 'sid') | values {k:0, tid:sid, xy:_gp_fwd(32198, lon, lat), v:z}) (where has(this, 'cid') | values {k:0, cid, xy:_gp_fwd(32198, lon, lat)}) | join as {P, C} on P.k = C.k | values {cid:C.cid, tid:P.tid, v:P.v, d:sqrt(pow(P.xy[0] - C.xy[0], 2.0) + pow(P.xy[1] - C.xy[1], 2.0))} | fork (geo_idw 2.0, 5, null | values {nmax:5, cid, n, pred:round(pred * 1e5) / 1e5}) (geo_idw 2.0, null, 3000.0 | values {maxdist:3000, cid, n, pred:pred is null ? null : round(pred * 1e5) / 1e5}) | sort this" ~/stations.json ~/targets.json
```
```mdtest-output
{maxdist:3000,cid:1,n:1,pred:41.5}
{maxdist:3000,cid:2,n:1,pred:46.}
{nmax:5,cid:1,n:5,pred:43.88683}
{nmax:5,cid:2,n:5,pred:37.19315}
```

gstat: `nmax = 5`, 43.88683 and 37.19315; `maxdist = 3000`, 41.5 and 46 (a single station within 3 km of each
place).

---

The same, from the points, without writing the pairs (the stations become points `{tid, lon, lat, v}`):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:z} : {cid, lon, lat} | geo_idw_points 32198, 2.0, null, 3000.0 | values {cid, n, pred:round(pred * 1e5) / 1e5}" ~/stations.json ~/targets.json
```
```mdtest-output
{cid:1,n:1,pred:41.5}
{cid:2,n:1,pred:46.}
```

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

Use inverse distance weighting for a quick estimate between measuring points: the value at a place is a mean
of the nearby stations, the nearer the heavier.  It never goes beyond the range of the values measured, so it
flattens trends and cannot extrapolate.  Far from every station, the distances become nearly equal and the
estimate tends to the plain mean of the stations used; IDW gives no measure of uncertainty.  Give `<maxdist>` to
leave such places without an estimate.

Fifteen weather stations around Québec City, at the places of the municipalities they are named after, with a
made-up mean annual temperature `t` (°C) that falls toward the north, and three places to estimate:

```mdtest-input meteo.json
{"sid":1,"place":"L'Ancienne-Lorette","lon":-71.39,"lat":46.79,"t":3.8}
{"sid":2,"place":"Lévis","lon":-71.18,"lat":46.8,"t":3.9}
{"sid":3,"place":"Stoneham","lon":-71.37,"lat":47.0,"t":3.0}
{"sid":4,"place":"Lac-Beauport","lon":-71.29,"lat":46.96,"t":3.2}
{"sid":5,"place":"Château-Richer","lon":-71.03,"lat":46.97,"t":3.1}
{"sid":6,"place":"Saint-Augustin-de-Desmaures","lon":-71.46,"lat":46.74,"t":4.0}
{"sid":7,"place":"Sainte-Catherine-de-la-Jacques-Cartier","lon":-71.62,"lat":46.85,"t":3.6}
{"sid":8,"place":"Shannon","lon":-71.51,"lat":46.88,"t":3.8}
{"sid":9,"place":"Sainte-Brigitte-de-Laval","lon":-71.2,"lat":47.0,"t":2.8}
{"sid":10,"place":"L'Ange-Gardien","lon":-71.1,"lat":46.92,"t":3.1}
{"sid":11,"place":"Boischatel","lon":-71.15,"lat":46.9,"t":3.6}
{"sid":12,"place":"Saint-Lambert-de-Lauzon","lon":-71.21,"lat":46.59,"t":4.8}
{"sid":13,"place":"Pont-Rouge","lon":-71.7,"lat":46.76,"t":4.4}
{"sid":14,"place":"Lac-Delage","lon":-71.4,"lat":46.96,"t":3.2}
{"sid":15,"place":"Saint-Gabriel-de-Valcartier","lon":-71.47,"lat":46.94,"t":3.4}
```
```mdtest-input cibles.json
{"cid":"Québec, Parliament Hill","lon":-71.214,"lat":46.809}
{"cid":"Wendake","lon":-71.36,"lat":46.87}
{"cid":"Saint-Ferréol-les-Neiges","lon":-70.85,"lat":47.12}
```

---

**What is the mean temperature at three places without a station?**  All the stations, power 2:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_idw_points 32198, 2.0, null, null | values {cid, n, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",n:15,t:3.8}
{cid:"Saint-Ferréol-les-Neiges",n:15,t:3.3}
{cid:"Wendake",n:15,t:3.5}
```

Saint-Ferréol-les-Neiges, north-east of every station, gets a mean of the stations (3.3 °C), though it is likely colder: see [kriging](geo_krige.md#common-uses) and [thin plate splines](geo_tps.md#common-uses).

---

**Only the nearby stations**: at most 4 within 15 km.  A place with none gets a null, not a guess:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_idw_points 32198, 2.0, 4, 15000.0 | values {cid, n, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",n:3,t:3.9}
{cid:"Saint-Ferréol-les-Neiges",n:0,t:null}
{cid:"Wendake",n:4,t:3.4}
```
