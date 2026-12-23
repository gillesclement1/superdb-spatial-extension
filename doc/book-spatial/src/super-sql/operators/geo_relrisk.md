# geo_relrisk, geo_relrisk_bw

*Operators*

The relative risk of cases among controls, by kernel smoothing, and the choice of its bandwidth

## Synopsis

```
geo_relrisk <epsg>, <sigma>
geo_relrisk_bw <epsg>, <window>, <method>
```
```
geo_relrisk     input: {pid: any, lon: number, lat: number, case: bool}   (a point: a case, or a control)
                       {cid: any, lon: number, lat: number}               (a target, optional)
                output: {pid, case, p, rr, p_norm, rr_norm}   (each point, from the others)
                        {cid, p, rr, p_norm, rr_norm}         (each target)
geo_relrisk_bw  input: {pid, lon, lat, case}
                output: {method, sigma, iopt, at_limit, hmin, hmax, n, n_case, cv: [{h, cv}]}   (one row)
```

Library: `geo-relrisk.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq` and `geo-pattern.spq`).  Equivalents in R: `spatstat::relrisk(X, sigma, at = "points")` (with
`relative` and `normalise`) and `spatstat::bw.relrisk(X, method)`, X a point pattern marked control and case.  No
equivalent in PostGIS.

## Description

Where are the cases more frequent than the controls?  With D_case and D_control the kernel densities of the two
kinds of points at a place (spatstat's isotropic Gaussian kernel, of standard deviation `<sigma>` metres):

- `p = D_case / (D_case + D_control)`, the probability that a point there is a case (relrisk);
- `rr = D_case / D_control`, the risk of a case relative to a control (`relative = TRUE`);
- `p_norm = p × n / n_case` and `rr_norm = rr × n_control / n_case` (`normalise = TRUE`): `rr_norm` is the ratio
  of the two densities, each of total mass 1; 1 where the cases are as frequent as everywhere.

At a point, the densities come from the other points (leave-one-out, as relrisk at the points); at a target, from
all of them (spatstat's `densityfun` of each kind).  The points and targets are projected to `<epsg>` (in metres,
as [geo_kest](geo_kest.md): degrees and Web Mercator are refused).  As spatstat, a sum takes the points within 8
`<sigma>`, and, at the points, at least within twice the largest distance from a point to its nearest neighbour.
relrisk's edge correction divides both densities at a place by the same mass of the kernel in the window: it
cancels in `p` and `rr`, so no window is needed.

The sums are scaled by the weight of the nearest point, so that they never underflow: spatstat computes them as
they are and, when the total falls below 8 times the machine epsilon (a threshold that depends on the unit of the
coordinates), gives `p` the kind of the nearest point; here `p` is computed.  A place where the controls weigh
nothing has no finite `rr`, and a target with no point within 8 `<sigma>` no `p`: such a place is an error, the
others are computed.  Fewer than 2 points, or a single kind, is an error; `case` must be true or false.

**geo_relrisk_bw** chooses `<sigma>` as bw.relrisk: 32 bandwidths from `hmin` to `hmax` (a geometric sequence),
and for each a cross-validation score `cv`, the smallest of which gives `sigma` (`iopt` its rank, from 1;
`at_limit` true when it is the first or the last: spatstat then warns that the range is too narrow).  `<method>`
is `"likelihood"` (bw.relrisk's default: cv = -mean log p_i, p_i the probability of the kind of point i from the
others) or `"leastsquares"` (cv = mean (y_i - p_i)², y_i 1 for a case).  `hmin` = the larger of the smallest
distance between two different points (not at the same place, or not of the same kind) and 0.15 / sqrt(n_max /
area) / 5; `hmax` = the smaller of a quarter of the diagonal of the window's box and 0.15 / sqrt(n_min / area) × 20,
at least 2 `hmin` (n_max and n_min the counts of the two kinds).  The window is a rectangle in `<epsg>`
`{xmin, ymin, xmax, ymax}`, or a Polygon or MultiPolygon in lon/lat, as geo_kest's; a point outside is an error,
left out (as `ppp`).  A `cv` that is not finite (a kind with a single point: log 0) is null; no finite `cv` at all
is an error.

**The same numbers as spatstat.**  `validation/geostat/validate3.sh` compares every number on three marked patterns
of spatstat moved to Quebec Lambert (amacrine, 294 points; the black and red oaks of Lansing Woods, 481; ants' nests,
97, in a polygon): p, rr and their norms at the points for 7 bandwidths, at 160 targets, and bw.relrisk's 32
scores by both methods: within a relative 6e-11.  The gaps come from the projection (the extension and PROJ differ
by a few nanometres, and the kernel's exponent d² / 2 sigma² magnifies them at small sigma): with the same
coordinates, 6e-14.

**Size.**  The pairs of points (the points times the points and the targets) are all formed: more than 20,000,000
is refused (about 4,400 points).  geo_relrisk_bw forms them once; its time goes to the weights and the sums of
each point at each of the 32 bandwidths, within the cutoffs: at 4,470 points (near the limit), 153 s and 3.9 GB.
The weights are computed as `exp(-((d - d_min) / sigma) ((d + d_min) / sigma) / 2)`, so that no square of a
distance or of sigma underflows: with a sigma of 1e-200 metres, p is the type of the nearest point.  Measured on the 1,334 municipal centroids of Quebec (cases: a value above a
threshold), sigma 20 km:

| Operation | Time | Memory | spatstat |
|---|---|---|---|
| geo_relrisk, at the points | 1.0 s | 296 MB | 0.01 s |
| geo_relrisk, the points and 1,600 targets | 3.6 s | 800 MB | |
| geo_relrisk_bw, likelihood | 12.6 s | 385 MB | 0.18 s |
| geo_relrisk_bw, least squares | 13.2 s | 400 MB | 0.10 s |

## Examples

---

```mdtest-input cases.json
{"pid": 1, "lon": -71.16313, "lat": 46.86836, "case": false}
{"pid": 2, "lon": -71.11144, "lat": 46.90849, "case": false}
{"pid": 3, "lon": -71.22172, "lat": 46.80195, "case": true}
{"pid": 4, "lon": -71.3413, "lat": 46.81312, "case": false}
{"pid": 5, "lon": -71.06699, "lat": 46.84979, "case": false}
{"pid": 6, "lon": -71.21522, "lat": 46.81771, "case": true}
{"pid": 7, "lon": -71.20928, "lat": 46.76931, "case": true}
{"pid": 8, "lon": -71.18687, "lat": 46.83479, "case": false}
{"pid": 9, "lon": -71.21164, "lat": 46.82046, "case": true}
{"pid": 10, "lon": -71.26616, "lat": 46.90327, "case": false}
{"pid": 11, "lon": -71.12028, "lat": 46.75192, "case": false}
{"pid": 12, "lon": -71.21809, "lat": 46.81582, "case": true}
{"pid": 13, "lon": -71.16476, "lat": 46.74534, "case": false}
{"pid": 14, "lon": -71.34947, "lat": 46.89428, "case": true}
{"pid": 15, "lon": -71.21789, "lat": 46.82539, "case": true}
{"pid": 16, "lon": -71.05527, "lat": 46.89448, "case": false}
{"pid": 17, "lon": -71.26321, "lat": 46.9123, "case": false}
{"pid": 18, "lon": -71.23752, "lat": 46.81706, "case": true}
{"pid": 19, "lon": -71.28857, "lat": 46.9082, "case": false}
{"pid": 20, "lon": -71.14281, "lat": 46.91331, "case": false}
{"pid": 21, "lon": -71.21206, "lat": 46.81583, "case": true}
{"pid": 22, "lon": -71.24164, "lat": 46.75319, "case": false}
{"pid": 23, "lon": -71.30629, "lat": 46.73303, "case": false}
{"pid": 24, "lon": -71.22517, "lat": 46.83031, "case": true}
{"pid": 25, "lon": -71.34899, "lat": 46.85559, "case": false}
{"pid": 26, "lon": -71.24863, "lat": 46.78199, "case": false}
{"pid": 27, "lon": -71.21427, "lat": 46.81168, "case": true}
{"pid": 28, "lon": -71.25526, "lat": 46.81624, "case": true}
{"pid": 29, "lon": -71.1386, "lat": 46.7314, "case": false}
{"pid": 30, "lon": -71.21745, "lat": 46.81973, "case": true}
```

```mdtest-input risk-places.json
{"cid":1,"lon":-71.22,"lat":46.82}
{"cid":2,"lon":-71.1,"lat":46.75}
```

Thirty points near Quebec City, thirteen of them cases, most of those around one place.  The bandwidth first:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "fork (geo_relrisk_bw 32198, {xmin:-218000.0, ymin:306000.0, xmax:-193000.0, ymax:330000.0}, 'likelihood') (geo_relrisk_bw 32198, {xmin:-218000.0, ymin:306000.0, xmax:-193000.0, ymax:330000.0}, 'leastsquares') | values {method, sigma:round(sigma * 10) / 10, iopt, at_limit, hmin:round(hmin * 10) / 10, hmax:round(hmax * 10) / 10} | sort method" ~/cases.json
```
```mdtest-output
{method:"leastsquares",sigma:2298.8,iopt:20,at_limit:false,hmin:281.3,hmax:8663.9}
{method:"likelihood",sigma:3577.5,iopt:24,at_limit:false,hmin:281.3,hmax:8663.9}
```

spatstat: `bw.relrisk(X)` 3577.5 and `bw.relrisk(X, "leastsquares")` 2298.8, X the points in Quebec Lambert in the
same rectangle, marked control and case.

---

The risk at the two places, sigma 2 km:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "geo_relrisk 32198, 2000.0 | where has(this, 'cid') | values {cid, p:round(p * 1e4) / 1e4, rr:round(rr * 1e4) / 1e4, p_norm:round(p_norm * 1e4) / 1e4, rr_norm:round(rr_norm * 1e4) / 1e4}" ~/cases.json ~/risk-places.json
```
```mdtest-output
{cid:1,p:0.9602,rr:24.1371,p_norm:2.2159,rr_norm:31.5639}
{cid:2,p:0.0001,rr:0.0001,p_norm:0.0002,rr_norm:0.0001}
```

At the first place, 96 % of the density is cases: their density is 32 times that of the controls (each
normalised).  spatstat: `densityfun(split(X)$case, 2000, edge = FALSE)` and the same for the controls, at the two
places, give these ratios.

---

At the points, each from the others:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "geo_relrisk 32198, 2000.0 | head 5 | values {pid, case, p:round(p * 1e4) / 1e4}" ~/cases.json
```
```mdtest-output
{pid:1,case:false,p:0.1549}
{pid:2,case:false,p:0.}
{pid:3,case:true,p:0.9334}
{pid:4,case:false,p:0.0788}
{pid:5,case:false,p:0.}
```

spatstat: `relrisk(X, sigma = 2000, at = "points")`, 0.1549, 0, 0.9334, 0.0788, 0.
