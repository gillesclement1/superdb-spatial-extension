# geo_tps_points

*Operator*

The thin plate spline of a value measured at points, at targets: the smoothest surface through the points, or
near them

## Synopsis

```
geo_tps_points <epsg>, <lambda>
```
```
geo_tps_points  input: {tid: any, lon: number, lat: number, v: number}   (a point)
                       {cid: any, lon: number, lat: number}              (a target)
                output: {cid, pred}                                      (one row per target, in order of cid)
```

Library: `geo-tps.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq`, `geo-pattern.spq`, `geo-interp.spq` and `geo-krige.spq`).  Equivalent in R: `fields::Tps(x, v,
lambda = lambda, scale.type = "unscaled")` and its `predict` at the targets, `x` the points in the same projection.
No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `pred`: the units of `v`; `<lambda>`: the units of the kernel K, with r in metres, from 0 to 1e300 |
| Coordinate assumption | points and targets in longitude and latitude, projected to `<epsg>` in metres; degrees and Web Mercator are refused |
| Edge cases | fewer than 3 points, or points on a line: an error; two points at the same place: a singular system when `<lambda>` is 0, smoothed together otherwise; a target at a data point: the fitted value there |
| Limitations | the spline is global: more than 500 points, or more than 20,000,000 pairs of a target and a point, is refused; `<lambda>` is a parameter, not chosen by cross-validation as fields does |
| How to read the result | `<lambda>` 0 passes through every point; the larger it is, the smoother the surface, down to the least squares plane of the points |
| Related | [geo_krige_points](geo_krige.md), [geo_idw](geo_idw.md), [Interpolation](../statistiques/interpolation.md) |

## Description

The thin plate spline is the surface f that bends the least while following the points: it minimises
`sum (v_i - f(p_i))² + <lambda> J(f)`, J the bending energy (the integral of the squared second derivatives).
With `<lambda>` 0 it passes through every point (an interpolation, like [geo_idw](geo_idw.md) and
[geo_krige_points](geo_krige.md), but smooth and without a variogram); the larger `<lambda>`, the smoother the
surface, down to the least squares plane of the points.  The surface is
`f(p) = sum_i c_i K(|p - p_i|) + d0 + d1 x + d2 y`, with `K(r) = r² log(r) / (8 pi)` (fields' kernel), r in metres:
`<lambda>` is in the units of K, and the same value smooths more when the points are closer together; it goes from
0 to 1e300 (the system is divided by its largest diagonal before it is solved: at 1e200, the spline is the least
squares plane of the points).  fields'
`Tps` chooses lambda by generalised cross-validation when it is not given; here it is a parameter.

The points and targets are projected to `<epsg>`, in metres (as [geo_kest](geo_kest.md): degrees and Web
Mercator are refused).  The system holds all the points (the spline is global): solved once, in about 1 s at 150
points, 2 s at 300 and 4.6 s and 560 MB at 500; more than 500 points is refused (one error, no prediction), and
so are more than 20,000,000 pairs of a target and a point.  At least 3 points, not on a line (the plane would be
undetermined); two points at the same place make the system singular when `<lambda>` is 0 (two values at one
place), and are smoothed together otherwise.  A target at a data point gets the fitted value there (its value
when `<lambda>` is 0).

**The same numbers as fields.**  `validation/geostat/validate3.sh` compares the spline of fields' `Tps` at
targets and at the points (2,222 numbers) on two layers, the 155 samples of meuse (log of the zinc, in UTM 31N)
with `<lambda>` 0, 10, 1,000 and 100,000, and 400 points in Quebec Lambert with 0, 10,000 and 10,000,000: within a
relative 2e-10, and 2e-11 on meuse.  `Tps` refuses `lambda = 0`; there the reference solves the same equations in
R.  On the 400 points with `<lambda>` 0, the system is badly conditioned (points 42 m apart in a layer of 85 km:
condition 1e7, and terms a million times larger than the values): R passes through its points within 2e-9, the
extension within 8e-10, and the two agree within 2.2e-9.

Measured on subsets of the 1,334 municipal centroids of Quebec (a synthetic field), 1,600 targets, `<lambda>`
1,000,000:

| Points | Time | Memory | fields |
|---|---|---|---|
| 150 | 1.1 s | 164 MB | |
| 300 | 2.1 s | 303 MB | |
| 500 | 4.6 s | 557 MB | 0.13 s |

## Examples

---

```mdtest-input tps-stations.json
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
{"cid":1,"lon":-71.3,"lat":46.8}
{"cid":2,"lon":-71.1,"lat":46.9}
```

The forty stations of [geo_krige_points](geo_krige.md) and its two places: the spline through the stations
(`<lambda>` 0), then a smooth one (10,000,000):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -I geo-tps.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:z} : {cid, lon, lat} | fork (geo_tps_points 32198, 0.0 | values {lambda:0.0, cid, pred:round(pred * 1e4) / 1e4}) (geo_tps_points 32198, 1e7 | values {lambda:1e7, cid, pred:round(pred * 1e4) / 1e4}) | sort lambda, cid" ~/tps-stations.json
```
```mdtest-output
{lambda:0.,cid:1,pred:37.3616}
{lambda:0.,cid:2,pred:52.7222}
{lambda:10000000.,cid:1,pred:49.0751}
{lambda:10000000.,cid:2,pred:40.8026}
```

fields gives the same: `predict(Tps(x, z, lambda = 1e7, scale.type = "unscaled"), t)`, 49.0751 and 40.8026 (`x`
and `t` the stations and the places in EPSG:32198).  Kriging gave 46.6408 and 49.8395: the smooth spline follows
the general trend, the interpolating one the nearest stations.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

Use a thin plate spline for a smooth surface through the stations, without choosing a variogram.  `lambda` 0
passes exactly through every station; a larger `lambda` smooths, for noisy measures.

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

**The temperature at three places**, exact spline:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -I geo-tps.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_tps_points 32198, 0.0 | values {cid, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",t:3.9}
{cid:"Saint-Ferréol-les-Neiges",t:2.6}
{cid:"Wendake",t:3.7}
```

As kriging, the spline follows the trend beyond the stations (2.6 °C at Saint-Ferréol-les-Neiges).

---

**Smoothing**: a large `lambda` tends to a plane, the trend alone:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-interp.spq -I geo-krige.spq -I geo-tps.spq -s -c "values has(this, 'sid') ? {tid:sid, lon, lat, v:t} : {cid, lon, lat} | geo_tps_points 32198, 1e9 | values {cid, t:round(pred * 10) / 10}" ~/meteo.json ~/cibles.json
```
```mdtest-output
{cid:"Québec, Parliament Hill",t:3.8}
{cid:"Saint-Ferréol-les-Neiges",t:2.3}
{cid:"Wendake",t:3.6}
```
