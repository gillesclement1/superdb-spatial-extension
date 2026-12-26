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

## At a Glance

| | |
|---|---|
| Units | `<sigma>`, `hmin`, `hmax`, `h`: metres; `p`, `p_norm`: probabilities; `rr`, `rr_norm`: ratios, no unit |
| Coordinate assumption | points and targets in longitude and latitude, projected to `<epsg>` in metres; degrees and Web Mercator are refused.  The window of `geo_relrisk_bw`: a rectangle in `<epsg>`, or a Polygon or MultiPolygon in longitude and latitude |
| Edge cases | a place where the controls weigh nothing (no finite `rr`), or a target with no point within 8 `<sigma>`: an error for that place, the others computed; fewer than 2 points, or a single kind: an error; in `geo_relrisk_bw`, a point outside the window: an error, left out, and a `cv` that is not finite: null |
| Limitations | more than 20,000,000 pairs is refused (about 4,400 points); `geo_relrisk_bw` tries 32 bandwidths from `hmin` to `hmax`: `at_limit` true means the range is too narrow |
| How to read the result | `rr_norm` is 1 where the cases are as frequent as everywhere, above where they are more frequent |
| Related | [geo_kde](geo_kde.md), [geo_kest](geo_kest.md), [Point Patterns](../statistiques/points.md) |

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

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of the island of Montréal in hexagons of 1 km², the relative risk of the collisions that hurt a pedestrian against the other collisions: above 1.25 in Côte-des-Neiges–Notre-Dame-de-Grâce and its neighbours and in a pocket around Saint-Léonard and Villeray; under 0.5 in the industrial areas of Saint-Laurent and Dorval and in the east end; most of the island near 1](../../images/maps/relrisk-pedestrians-montreal.svg)

<small>Contains data from Ville de Montréal, "Collisions routières" (2012–2021), Données ouvertes de la Ville de Montréal, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Aggregated to hexagons by the authors. Not endorsed by the Ville de Montréal. Accessed 2026-12-25.</small><br>
<small>Basemap: Ville de Montréal open data — *Limites administratives de l'agglomération de Montréal* and *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), accessed 2026-12-25; modified for display; not endorsed by the Ville de Montréal.</small>

Of the 218 261 collisions located by the Ville de Montréal from 2012 to 2021, 10 722 hurt a pedestrian.  Where are
they over-represented?  The relative risk (`rr_norm`, the ratio of the two densities, each of total mass 1) is
above 1.25 in Côte-des-Neiges–Notre-Dame-de-Grâce, Côte-Saint-Luc, Hampstead and Westmount, and in a pocket around
Saint-Léonard and Villeray, dense residential districts.  The map shows where collisions with a pedestrian are
over-represented, not why: the data do not measure walking, and `rr_norm` compares the collisions that hurt a
pedestrian with the other collisions, not with the number of pedestrians or residents.  It is below 0.5 in the industrial
areas of Saint-Laurent and Dorval and in the east end, where the collisions are between vehicles.  The collisions
are located by an automated geocoding, which may be imprecise, and the motorway network is not in the data.

**How the map is made.**  The repository holds only counts, per hexagon of 0.25 km²
([data/collisions](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/collisions): `ped`,
the collisions with a pedestrian victim, `other` the others); no collision, street, date or hour.  geo_relrisk forms
every pair of points and refuses more than 20 million: the script takes a reproducible sample at the centres of the
hexagons, one pedestrian collision in 9 and one other collision in 180 (2 342 points), which leaves `rr_norm`
unchanged in expectation, since each density is divided by its own total.  The targets are the 494 hexagons of 1
km² whose centre is on land; the Gaussian kernel has a standard deviation of 1.2 km (geo_relrisk_bw's likelihood
criterion keeps falling up to its upper bound, 3.3 km, which would flatten the map).  A hexagon with fewer than 20
pedestrian collisions within 1.5 km is left blank: its estimate would come from the tails of distant kernels.  The
script [relrisk-pedestrians.sh](../../scripts/maps/relrisk-pedestrians.sh) draws the map from the data, in SuperSQL
only (`sh doc/book-spatial/src/scripts/maps/relrisk-pedestrians.sh data map.svg` at the root of the repository);
[fetch-stats.sh](../../scripts/maps/fetch-stats.sh) downloads the sources and rebuilds the data.

The same steps on the 274 hexagons of 0.25 km² between Saint-Laurent and Côte-des-Neiges (one pedestrian collision
in 3, one other collision in 60), at two targets:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -I geo-hex.spq -s -c "
  fork
    ( from '../../../../data/collisions/montreal-hex.jsonl'
      | values {c, r, ped, other, x:geo_hex_center(c, r, 0.25)}
      | where x[0] > -73.74 and x[0] < -73.60 and x[1] > 45.47 and x[1] < 45.53
      | fork ( values {c, r, case:true, m:(ped + 1) / 3} ) ( values {c, r, case:false, m:(other + 30) / 60} )
      | where m > 0 | unnest i:=_st_range(m) with c, r, case
      | values {pid:f'{c}_{r}_{case}_{i}', lon:geo_hex_center(c, r, 0.25)[0], lat:geo_hex_center(c, r, 0.25)[1], case} )
    ( values {cid:'Côte-des-Neiges', lon:-73.625, lat:45.495}, {cid:'Saint-Laurent', lon:-73.70, lat:45.50} )
  | geo_relrisk 32198, 1000.0 | where has(this, 'cid') | values {cid, rr_norm:round(rr_norm * 100.0) / 100.0} | sort cid"
```
```mdtest-output
{cid:"Côte-des-Neiges",rr_norm:1.42}
{cid:"Saint-Laurent",rr_norm:0.72}
```

In Côte-des-Neiges, the share of collisions that hurt a pedestrian is 1.4 times that of the whole area; in the
industrial south of Saint-Laurent, 0.7 times.

---

Use the relative risk when the points of interest (cases) must be compared with a background (controls): sites
cluster where buildings cluster, so the question is where they are over-represented.  Read `p` as the probability that a point there is a case (0 to 1), and `rr` as the density of
cases over that of controls; `rr_norm` is 1 where cases are as frequent as everywhere, above 1 where they are more
frequent.

```mdtest-input sites.json
{"tid":1,"kind":"site","lon":-71.2271,"lat":46.8122}
{"tid":2,"kind":"site","lon":-71.2232,"lat":46.8116}
{"tid":3,"kind":"site","lon":-71.2246,"lat":46.8139}
{"tid":4,"kind":"site","lon":-71.2303,"lat":46.8151}
{"tid":5,"kind":"site","lon":-71.2306,"lat":46.8145}
{"tid":6,"kind":"site","lon":-71.2302,"lat":46.8117}
{"tid":7,"kind":"site","lon":-71.2259,"lat":46.8176}
{"tid":8,"kind":"site","lon":-71.2295,"lat":46.8128}
{"tid":9,"kind":"site","lon":-71.2235,"lat":46.8186}
{"tid":10,"kind":"site","lon":-71.2241,"lat":46.8142}
{"tid":11,"kind":"site","lon":-71.2193,"lat":46.8114}
{"tid":12,"kind":"site","lon":-71.2207,"lat":46.8133}
{"tid":13,"kind":"site","lon":-71.2784,"lat":46.7718}
{"tid":14,"kind":"site","lon":-71.2537,"lat":46.8416}
{"tid":15,"kind":"site","lon":-71.2729,"lat":46.8182}
{"tid":16,"kind":"site","lon":-71.2042,"lat":46.7972}
{"tid":17,"kind":"site","lon":-71.2178,"lat":46.7663}
{"tid":18,"kind":"site","lon":-71.2911,"lat":46.7806}
{"tid":19,"kind":"site","lon":-71.1979,"lat":46.8028}
{"tid":20,"kind":"site","lon":-71.2529,"lat":46.8186}
{"tid":21,"kind":"building","lon":-71.232,"lat":46.79}
{"tid":22,"kind":"building","lon":-71.1808,"lat":46.8299}
{"tid":23,"kind":"building","lon":-71.2634,"lat":46.8174}
{"tid":24,"kind":"building","lon":-71.2212,"lat":46.8475}
{"tid":25,"kind":"building","lon":-71.1906,"lat":46.7888}
{"tid":26,"kind":"building","lon":-71.153,"lat":46.7718}
{"tid":27,"kind":"building","lon":-71.2373,"lat":46.8357}
{"tid":28,"kind":"building","lon":-71.2772,"lat":46.8089}
{"tid":29,"kind":"building","lon":-71.2941,"lat":46.8268}
{"tid":30,"kind":"building","lon":-71.1853,"lat":46.8173}
{"tid":31,"kind":"building","lon":-71.1687,"lat":46.7914}
{"tid":32,"kind":"building","lon":-71.1957,"lat":46.8194}
{"tid":33,"kind":"building","lon":-71.213,"lat":46.8056}
{"tid":34,"kind":"building","lon":-71.174,"lat":46.8545}
{"tid":35,"kind":"building","lon":-71.2289,"lat":46.8264}
{"tid":36,"kind":"building","lon":-71.2909,"lat":46.8301}
{"tid":37,"kind":"building","lon":-71.2029,"lat":46.8593}
{"tid":38,"kind":"building","lon":-71.1767,"lat":46.7885}
{"tid":39,"kind":"building","lon":-71.2421,"lat":46.8269}
{"tid":40,"kind":"building","lon":-71.2966,"lat":46.8062}
```

---

**Where are contaminated sites over-represented among buildings?**  The sites are cases, the other buildings controls; the three highest:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "values {pid:tid, lon, lat, case:kind == 'site'} | geo_relrisk 32198, 1500.0 | where case | sort -r p | head 3 | values {pid, p:round(p * 100) / 100, rr:round(rr * 100) / 100}" ~/sites.json
```
```mdtest-output
{pid:13,p:0.9,rr:8.77}
{pid:6,p:0.81,rr:4.16}
{pid:1,p:0.81,rr:4.14}
```

Around these sites, 8 or 9 points in 10 are contaminated sites, where half of all the points are: the three are in
the cluster of Saint-Roch.

---

**Choose the smoothing.**  The bandwidth that best predicts which points are cases, by likelihood cross-validation:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "values {pid:tid, lon, lat, case:kind == 'site'} | geo_relrisk_bw 32198, {type:'Polygon',coordinates:[[[-71.30,46.76],[-71.15,46.76],[-71.15,46.86],[-71.30,46.86],[-71.30,46.76]]]}, 'likelihood' | values {method, sigma:round(sigma), at_limit}" ~/sites.json
```
```mdtest-output
{method:"likelihood",sigma:1293.,at_limit:false}
```

`at_limit` false: the best `sigma`, 1.3 km, lies inside the range tried.

---

**The risk at chosen places**: give target rows `{cid, lon, lat}` with the points.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "fork (from '$HOME/sites.json' | values {pid:tid, lon, lat, case:kind == 'site'}) (values {cid:'Saint-Roch', lon:-71.225, lat:46.815}, {cid:'Sillery', lon:-71.25, lat:46.775}) | geo_relrisk 32198, 1500.0 | where has(this, 'cid') | values {cid, rr:round(rr * 100) / 100}"
```
```mdtest-output
{cid:"Sillery",rr:1.95}
{cid:"Saint-Roch",rr:4.19}
```

At Saint-Roch, the density of sites is 4.2 times that of the other buildings.
