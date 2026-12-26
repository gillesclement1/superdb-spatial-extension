# geo_gwr, geo_gwr_bw

*Operators*

Geographically weighted regression: a regression whose coefficients vary from place to place, and the criteria
for its bandwidth

## Synopsis

```
geo_gwr <kernel>, <bw>
geo_gwr_bw <kernel>, <bws>
```
```
input:   {cid: any, tid: any, d: number, y: number, x1: number, x2: number}   (x2 null or absent: one covariate)
geo_gwr     output: {cid, beta, se, t, yhat, residual, stud_residual, local_r2, diag}   (one row per data point)
geo_gwr_bw  output: {bw, cv, aicc, trs, singular}                                     (one row per bandwidth)
```

Library: `geo-gw.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq` and
`geo-points.spq`).  Equivalents in R: `GWmodel::gwr.basic(y ~ x1 + x2, data, bw, kernel, adaptive = FALSE)`, and
`gwr.cv` and `gwr.aic`, the criteria `bw.gwr` minimises.  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `<bw>`, `<bws>`: the units of `d`; `beta`: units of y per unit of each covariate; `yhat`, `residual`: the units of y; `t`, `stud_residual`, `local_r2`: no unit |
| Coordinate assumption | the distances as given by the caller: planar in a projection as GWmodel, or geodesic |
| Edge cases | a local regression with fewer points of weight above 0 than parameters, or with collinear covariates, is singular: one error per such point and nothing else; fewer than 4 data points, `x2` in some rows only, a `cid` without its own pair, or a null or NaN value: an error; in `geo_gwr_bw`, singular fits are counted in `singular`, and `cv`, `aicc` and `trs` are then null |
| Limitations | a fixed bandwidth, one or two covariates; `<bws>` holds 1 to 200 bandwidths given by the caller (no golden-section search); every pair of weight above 0 must be in the input |
| How to read the result | the map of a local slope shows where the relation is strong, weak or reversed |
| Related | [geo_gwss](geo_gwss.md), [geo_idw](geo_idw.md) for the pairs, [Geographically Weighted Models](../statistiques/gw.md) |

## Description

A global regression gives one slope for the whole territory.  GWR fits, at each data point, a regression of y on
an intercept, x1 and x2 in which every other point counts by a weight that falls with its distance: the kernel
`<kernel>` with the fixed bandwidth `<bw>` (`"gaussian"` exp(-(d/b)²/2), `"exponential"` exp(-d/b), `"bisquare"`
(1 - (d/b)²)² up to b, `"tricube"` (1 - (d/b)³)³ up to b, `"boxcar"` 1 up to b, as GWmodel).  The map of a local
slope shows where the relation is strong, weak or reversed.

The input is the pairs {cid, tid, d}: a regression point, a data point and their distance, as for
[geo_idw](geo_idw.md): planar in a projection as GWmodel (below), or geodesic.  Each row carries the data of tid
(y, x1, x2).  As gwr.basic without `regression.points`, the regression points are the data points: every tid is
a cid, with its pair to itself (d 0).  Every pair of weight above 0 must be there: all of them for the gaussian and
exponential kernels, those within the bandwidth for the others.

Output, as gwr.basic with its hat matrix S: `beta` [intercept, x1, x2], `se` and `t` the local standard errors and
t values (sigma² = RSS / edf), `yhat` and `residual`, `stud_residual` (over sigma times the root of the diagonal
of (I - S)(I - S)'), `local_r2` (1 - Σ w (y - yhat)² / Σ w (y - mean y)²), and `diag`, the same for every row:
`n`, `rss`, `edf` = n - 2 tr(S) + tr(S'S), `enp` = n - edf (GWmodel's effective number of parameters), `trs` =
tr(S), `aic`, `aicc`, `bic`, `r2`, `r2_adj`, with GWmodel's formulas.  With one covariate, the third entries are
null.

Each local regression is solved with the covariates less those of its point, which keeps the system well
conditioned (the latitude, 47 ± 1, against the intercept): on the municipalities below, the slopes agree with R's
`lm` (QR) within 1e-13, while gwr.basic's solve of the raw system is off by up to 2e-7 on a slope near 0.  A local
regression with too few points of weight above 0 (fewer than the parameters), or with collinear covariates, is
singular: geo_gwr then gives one error per such point and nothing else, where GWmodel still prints numbers.  Fewer
than 4 data points, x2 in some rows only, a cid without its own pair, or a null or NaN value are errors.

**geo_gwr_bw** gives, for each bandwidth of the array `<bws>` (1 to 200), the two criteria of bw.gwr: `cv`, the
leave-one-out score of gwr.cv, Σ (y_i - yhat_-i)², with yhat_-i fitted at i without i; and `aicc`, as gwr.aic.
bw.gwr searches the bandwidth by golden section; here the caller gives the candidates, a grid then a finer one
about the best (the pairs must cover the largest).  When a local fit (with or without its point) is singular,
`singular` counts them and `cv`, `aicc` and `trs` are null; GWmodel gives Inf or a score from such fits.

Measured on 1,051 municipalities of southern Québec (log of the density on the log of the area and the latitude,
bisquare of 100 km, 362,295 pairs within 150 km): geo_gwr 0.3 s and 220 MB (GWmodel 0.04 s); geo_gwr_bw, three
bandwidths, 1.0 s; cv equal to gwr.cv's within 1e-12, diagnostics within 2e-11.

## Examples

---

```mdtest-input gw.json
{"tid":1,"px":2772.49794220552,"py":1347.34967723489,"x1":3.302,"x2":173.876,"y":4.6066}
{"tid":2,"px":5.18312910571694,"py":7523.63343257457,"x1":9.6794,"x2":80.8,"y":11.0268}
{"tid":3,"px":5106.08372977003,"py":1740.83606572822,"x1":4.7576,"x2":136.342,"y":10.2241}
{"tid":4,"px":140.479083638638,"py":5798.33135474473,"x1":1.0996,"x2":121.335,"y":1.3414}
{"tid":5,"px":646.897766273469,"py":7513.12012318522,"x1":6.0774,"x2":93.921,"y":9.1233}
{"tid":6,"px":9548.49225468934,"py":1827.97547895461,"x1":8.387,"x2":142.337,"y":24.4241}
{"tid":7,"px":864.958912134171,"py":573.405064642429,"x1":3.4181,"x2":138.664,"y":4.0429}
{"tid":8,"px":2899.75009160116,"py":4984.87691162154,"x1":2.8495,"x2":117.564,"y":5.0754}
{"tid":9,"px":8806.99172848836,"py":1921.67015979066,"x1":3.7842,"x2":138.369,"y":10.4253}
{"tid":10,"px":1232.16201318428,"py":6197.35140819103,"x1":6.5088,"x2":73.783,"y":9.8087}
{"tid":11,"px":1751.12922675908,"py":6860.47277413309,"x1":5.907,"x2":95.842,"y":9.0438}
{"tid":12,"px":4407.50271780416,"py":4255.48396538943,"x1":4.7531,"x2":64.144,"y":10.4112}
{"tid":13,"px":9071.8297357671,"py":4262.01716065407,"x1":3.4738,"x2":109.882,"y":11.0147}
{"tid":14,"px":8510.41866932064,"py":2045.11828254908,"x1":5.4565,"x2":67.527,"y":16.4306}
{"tid":15,"px":7339.87492742017,"py":9388.93928658217,"x1":7.2389,"x2":84.48,"y":19.3834}
{"tid":16,"px":5736.85721494257,"py":5357.28974733502,"x1":5.3131,"x2":97.655,"y":13.8419}
{"tid":17,"px":4817.65535892919,"py":2704.73998272792,"x1":3.6225,"x2":89.522,"y":9.1795}
{"tid":18,"px":3306.10994482413,"py":3323.44514783472,"x1":5.9059,"x2":32.251,"y":11.5489}
{"tid":19,"px":1576.60248922184,"py":3640.11540776119,"x1":2.8649,"x2":91.404,"y":5.0273}
{"tid":20,"px":4801.3405338861,"py":2202.99828564748,"x1":5.8031,"x2":108.418,"y":12.6989}
{"tid":21,"px":2037.12594695389,"py":508.657889440656,"x1":4.8705,"x2":53.316,"y":9.1176}
{"tid":22,"px":6803.6738759838,"py":4962.98735961318,"x1":5.631,"x2":116.325,"y":14.7928}
{"tid":23,"px":3637.88028014824,"py":5081.30460744724,"x1":3.7886,"x2":53.845,"y":7.8403}
{"tid":24,"px":3503.48383421078,"py":2359.25389686599,"x1":3.1848,"x2":91.226,"y":7.0324}
{"tid":25,"px":619.884438347071,"py":8137.3456842266,"x1":9.5232,"x2":96.664,"y":12.1419}
{"tid":26,"px":4830.17750550061,"py":4191.03485764936,"x1":3.7935,"x2":107.757,"y":8.3075}
{"tid":27,"px":3991.43285583705,"py":1913.99767063558,"x1":2.4043,"x2":111.671,"y":4.9094}
{"tid":28,"px":162.145779468119,"py":6488.99591062218,"x1":6.0129,"x2":160.466,"y":5.7338}
{"tid":29,"px":1250.83255348727,"py":8132.80704664066,"x1":3.2933,"x2":90.29,"y":4.79}
{"tid":30,"px":3981.49442393333,"py":2255.01514505595,"x1":1.9879,"x2":111.36,"y":3.707}
{"tid":31,"px":5049.17626501992,"py":3654.70392396674,"x1":7.4047,"x2":52.123,"y":17.2057}
{"tid":32,"px":3276.79358422756,"py":7646.07606455684,"x1":2.9443,"x2":120.132,"y":5.8098}
{"tid":33,"px":4117.79605317861,"py":143.792452290654,"x1":6.8765,"x2":112.772,"y":12.8618}
{"tid":34,"px":2024.13034392521,"py":4763.63509427756,"x1":3.9137,"x2":120.688,"y":5.8352}
{"tid":35,"px":8126.68203841895,"py":8105.86106032133,"x1":6.0262,"x2":70.278,"y":18.1267}
{"tid":36,"px":6420.31987197697,"py":2393.13981495798,"x1":4.2948,"x2":125.252,"y":10.0643}
{"tid":37,"px":2768.73307069764,"py":7654.23100208864,"x1":7.6531,"x2":150.929,"y":11.4867}
{"tid":38,"px":1035.56007146835,"py":1930.27812987566,"x1":2.7197,"x2":147.592,"y":3.8006}
{"tid":39,"px":2560.02754438668,"py":5870.07059017196,"x1":7.8262,"x2":77.008,"y":12.7858}
{"tid":40,"px":578.589488286525,"py":2230.74064822868,"x1":3.7956,"x2":91.542,"y":5.3255}
{"tid":41,"px":2474.55857461318,"py":7851.98322730139,"x1":4.1167,"x2":100.18,"y":7.2187}
{"tid":42,"px":2150.11228807271,"py":6771.69936243445,"x1":5.4873,"x2":83.021,"y":9.3695}
{"tid":43,"px":4936.73762306571,"py":4090.48257395625,"x1":6.1936,"x2":117.559,"y":13.1408}
{"tid":44,"px":6534.46026844904,"py":4088.54218199849,"x1":4.7599,"x2":103.197,"y":11.7063}
{"tid":45,"px":3290.25805229321,"py":2065.35162869841,"x1":0.8605,"x2":60.75,"y":2.762}
{"tid":46,"px":8638.87825980783,"py":2639.83892509714,"x1":6.1713,"x2":97.07,"y":17.8797}
{"tid":47,"px":6377.89903208613,"py":6913.68856932968,"x1":5.9788,"x2":57.439,"y":15.4688}
{"tid":48,"px":137.805955018848,"py":7404.03133211657,"x1":2.9868,"x2":92.413,"y":4.5014}
{"tid":49,"px":5291.64811130613,"py":5632.41333933547,"x1":7.5393,"x2":100.934,"y":15.6802}
{"tid":50,"px":8343.63039350137,"py":1430.74140418321,"x1":7.2478,"x2":98.949,"y":20.0505}
{"tid":51,"px":5028.55923492461,"py":7063.06485692039,"x1":6.685,"x2":115.474,"y":14.5833}
{"tid":52,"px":5977.6076558046,"py":899.552744813263,"x1":8.2412,"x2":109.972,"y":18.9158}
{"tid":53,"px":4255.95070933923,"py":4377.62292567641,"x1":5.8953,"x2":128.294,"y":10.3274}
{"tid":54,"px":3122.0464874059,"py":8220.75630770996,"x1":0.4022,"x2":109.349,"y":1.6093}
{"tid":55,"px":2219.2722489126,"py":6695.94350038096,"x1":4.8417,"x2":67.318,"y":7.7029}
{"tid":56,"px":4434.26229059696,"py":3027.6668118313,"x1":3.9539,"x2":131.876,"y":7.7475}
{"tid":57,"px":4125.24091312662,"py":9316.07491336763,"x1":4.1648,"x2":70.28,"y":9.1288}
{"tid":58,"px":8157.02560124919,"py":4485.97747599706,"x1":5.6098,"x2":134.487,"y":15.7595}
{"tid":59,"px":1626.58916786313,"py":5239.87929802388,"x1":4.9373,"x2":126.458,"y":6.5054}
{"tid":60,"px":5969.83389463276,"py":2452.11247354746,"x1":5.2102,"x2":134.86,"y":12.1386}
```

Sixty points in a square of 10 km (planar coordinates `px`, `py` in metres), where the effect of x1 on y grows from
west to east (y = 3 + (1 + px / 5000) x1 - 0.02 x2 + noise).  The local slopes of x1 at the first three points:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr 'bisquare', 4000.0 | head 3 | values {cid, b0:round(beta[0] * 1e5) / 1e5, b1:round(beta[1] * 1e5) / 1e5, b2:round(beta[2] * 1e7) / 1e7, se1:round(se[1] * 1e7) / 1e7, local_r2:round(local_r2 * 1e6) / 1e6}" ~/gw.json
```
```mdtest-output
{cid:1,b0:1.42511,b1:1.99425,b2:-0.0164481,se1:0.1248171,local_r2:0.979811}
{cid:2,b0:4.19837,b1:1.09976,b2:-0.026533,se1:0.0967353,local_r2:0.966102}
{cid:3,b0:1.11146,b1:2.22984,b2:-0.0123142,se1:0.1069221,local_r2:0.979073}
```

GWmodel: `gwr.basic(y ~ x1 + x2, sp, bw = 4000, kernel = "bisquare")`, the same: 1.42511, 1.99425, -0.0164481,
x1_SE 0.1248171, Local_R2 0.979811 at the first point.

---

The diagnostics (GWmodel: AICc 179.0205, enp 21.8347, R² 0.98118), and the slope of x1 from west to east (its
mean over thirds of px):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr 'bisquare', 4000.0 | head 1 | values {aicc:round(diag.aicc * 1e4) / 1e4, enp:round(diag.enp * 1e4) / 1e4, r2:round(diag.r2 * 1e6) / 1e6}" ~/gw.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "fork (values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr 'bisquare', 4000.0 | values {tid:cid, b1:beta[1]}) (values {tid, px}) | join as {G, P} on G.tid = P.tid | aggregate b1:=avg(G.b1) by third:=floor(P.px / 3334.0)::int64 | values {third, b1:round(b1 * 100) / 100} | sort third" ~/gw.json
```
```mdtest-output
{aicc:179.0205,enp:21.8347,r2:0.98118}
{third:0,b1:1.4}
{third:1,b1:2.13}
{third:2,b1:2.67}
```

---

The bandwidth: the CV score over a grid, then around its best (bw.gwr: 3,906 m):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr_bw 'bisquare', [3000.0, 3500.0, 4000.0, 5000.0, 6000.0, 8000.0] | values {bw, cv:cv is null ? null : round(cv * 1e3) / 1e3, singular}" ~/gw.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "values {k:0, p:this} | fork (pass) (pass) | join as {A, B} on A.k = B.k | values {cid:A.p.tid, tid:B.p.tid, d:sqrt(pow(A.p.px - B.p.px, 2.0) + pow(A.p.py - B.p.py, 2.0)), y:B.p.y, x1:B.p.x1, x2:B.p.x2} | geo_gwr_bw 'bisquare', [3800.0, 3850.0, 3900.0, 3950.0] | values {bw, cv:round(cv * 1e5) / 1e5}" ~/gw.json
```
```mdtest-output
{bw:3000.,cv:null,singular:2}
{bw:3500.,cv:84.563,singular:0}
{bw:4000.,cv:73.198,singular:0}
{bw:5000.,cv:91.432,singular:0}
{bw:6000.,cv:119.699,singular:0}
{bw:8000.,cv:185.027,singular:0}
{bw:3800.,cv:73.39074}
{bw:3850.,cv:73.03125}
{bw:3900.,cv:72.90963}
{bw:3950.,cv:72.98318}
```

At 3,000 m, two points keep fewer than three neighbours once left out: their fits are singular and the score is
null (gwr.cv: 1,979.8, from those fits).  The score is lowest near 3,900 m; bw.gwr finds 3,906 m (CV 72.9086).  The
slope of x1 rises from 1.40 in the west to 2.67 in the east, as the data were made.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of the census metropolitan area of Québec by dissemination area: the local slope of the owners' monthly shelter cost on the household income; steepest (6 $ or more per 1,000 $) in the northern and western suburbs, weaker in Sainte-Foy, negative in the old centre on both banks of the river, not significant in many areas](../../images/maps/gwr-housing-quebec.svg)

<small>Adapted from Statistics Canada, Census Profile, 2021 Census of Population (98-401-X2021006) and 2021 Census Boundary Files (92-160-X), reference date 2021. This does not constitute an endorsement by Statistics Canada of this product. Contains information licensed under the Open Government Licence – Canada (https://open.canada.ca/en/open-government-licence-canada). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

Across the 1 035 urban dissemination areas of the region of Québec, one regression gives 1.9 $ of monthly shelter
cost for owners per 1,000 $ of median household income.  The local slopes range from -5 to 12 $: the relation is
steepest in the northern and western suburbs (6 $ or more), weak in Sainte-Foy, and negative in the old centre, on
both banks of the river.  In 455 areas the local slope is not significant: there, the data are too few or too
noisy to tell the slope from zero, which does not show that it is zero.  One slope for the whole region hides places
where income says much about the cost of owning, and others where the data cannot tell.

**How the map is made.**  Two values of the Census Profile of 2021 for each dissemination area of the census
metropolitan area of Québec, the median total income of households and the median monthly shelter cost of owned
dwellings, with the cartographic boundaries
([data/statcan](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/statcan)).  A fixed
bisquare kernel needs enough neighbours everywhere: the regression keeps the areas with both values and at least 25
others within 4 km, the urban areas.  The distances are those between centroids in Québec Lambert; the bandwidth, 4
km, has the smallest `cv` and `aicc` of geo_gwr_bw among 2.5 to 8 km.  Significant means a local `t` of the slope
beyond ±1.96 (not corrected for the number of areas).  The script [gwr-housing.sh](../../scripts/maps/gwr-housing.sh)
draws the map from the data, in SuperSQL only (`sh doc/book-spatial/src/scripts/maps/gwr-housing.sh data map.svg`
at the root of the repository); [fetch-stats.sh](../../scripts/maps/fetch-stats.sh) downloads the sources and
rebuilds the data.

The same steps on the 312 areas of the centre (centroids between -71.32 and -71.18 of longitude, 46.77 and 46.85 of
latitude), bisquare of 3 km:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -o ~/da.bsup -c "
  from '../../../../data/statcan/quebec-da.jsonl' | where income is not null and owner_cost is not null
  | values {id:dauid, c:st_centroid(geometry).coordinates, y:owner_cost, x1:income / 1000.0}
  | where c[0] > -71.32 and c[0] < -71.18 and c[1] > 46.77 and c[1] < 46.85
  | values {id, xy:st_transform(st_point(c[0], c[1]), 4326, 32198).coordinates, y, x1}"
super -o ~/pairs.bsup -c "from '$HOME/da.bsup' | join (from '$HOME/da.bsup') as {a, b} on true
  | values {cid:a.id, tid:b.id, d:sqrt(pow(a.xy[0] - b.xy[0], 2) + pow(a.xy[1] - b.xy[1], 2)), y:b.y, x1:b.x1} | where d <= 3000.0"
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "
  geo_gwr 'bisquare', 3000.0 | values {b:beta[1], t:t[1]}
  | aggregate areas:=count(), negative:=count() filter (t <= -1.96), positive:=count() filter (t >= 1.96), b_min:=min(b), b_max:=max(b)
  | values {areas, negative, positive, b_min:round(b_min * 10) / 10, b_max:round(b_max * 10) / 10}" ~/pairs.bsup
```
```mdtest-output
{areas:312,negative:5,positive:63,b_min:-13.4,b_max:5.3}
```

In the centre alone, the slope is significant in 68 of the 312 areas, positive in 63 of them.

---

Use a geographically weighted regression when a relation may change from place to place: one regression per
municipality, on its neighbours weighted by distance.  Read `beta[1]` as the local slope, `local_r2` as how well
the local model fits.  Choose the bandwidth first with `geo_gwr_bw`: the smallest `aicc` wins.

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

Each municipality is a point at the centre of its square; `y` is its rate of sites per 1,000 people and `x` a
made-up share of industrial land (%).  Every pair of municipalities, with its geodesic distance `d`, is the input
of the operators:

---

**Choose the bandwidth.**  AICc for five bandwidths, in metres:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "
  from '$HOME/munis.json'
  | values {k:0, id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05,
            y:1000.0 * sites / pop, x:[4.0, 2.0, 3.0, 2.5, 5.0, 3.0, 2.0, 1.5, 9.0, 7.0, 3.5, 2.0, 12.0, 8.0, 4.0, 2.0][id - 1]}
  | fork (pass) (pass) | join as {A, B} on A.k = B.k
  | values {cid:A.id, tid:B.id, d:geo_geodesic(A.lon, A.lat, B.lon, B.lat), x:B.x, y:B.y}
  | values {cid, tid, d, y, x1:x} | geo_gwr_bw 'bisquare', [15000.0, 20000.0, 25000.0, 35000.0, 50000.0]
  | values {bw, aicc:round(aicc * 100) / 100}"
```
```mdtest-output
{bw:15000.,aicc:70.1}
{bw:20000.,aicc:30.22}
{bw:25000.,aicc:22.63}
{bw:35000.,aicc:18.07}
{bw:50000.,aicc:18.92}
```

35 km gives the smallest AICc.

---

**How many more sites per point of industrial land, municipality by municipality?**  The local slope at the four corners:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-gw.spq -s -c "
  from '$HOME/munis.json'
  | values {k:0, id, lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05,
            y:1000.0 * sites / pop, x:[4.0, 2.0, 3.0, 2.5, 5.0, 3.0, 2.0, 1.5, 9.0, 7.0, 3.5, 2.0, 12.0, 8.0, 4.0, 2.0][id - 1]}
  | fork (pass) (pass) | join as {A, B} on A.k = B.k
  | values {cid:A.id, tid:B.id, d:geo_geodesic(A.lon, A.lat, B.lon, B.lat), x:B.x, y:B.y}
  | values {cid, tid, d, y, x1:x} | geo_gwr 'bisquare', 35000.0 | where cid in [1, 4, 13, 16]
  | values {cid, slope:round(beta[1] * 1000) / 1000, local_r2:round(local_r2 * 100) / 100}"
```
```mdtest-output
{cid:1,slope:0.314,local_r2:0.83}
{cid:4,slope:0.309,local_r2:0.9}
{cid:13,slope:0.281,local_r2:0.95}
{cid:16,slope:0.288,local_r2:0.92}
```

The slopes are close, 0.28 to 0.31 more sites per 1,000 people per point of industrial land: in this made-up
region the relation is about the same everywhere.  Slopes that differ, or change sign, would show where it does
not hold.
