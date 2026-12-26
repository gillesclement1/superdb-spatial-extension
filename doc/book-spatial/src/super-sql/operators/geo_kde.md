# geo_kde, geo_kde_sum, geo_kde_bandwidth

*Operators*

Kernel density of points (quartic kernel), at any set of centres, and two rules for the bandwidth

## Synopsis

```
geo_kde <layer>, <h>
geo_kde_sum <h>
geo_kde_bandwidth <srid>, <method>
```
```
geo_kde            input:  {cid: any, lon: float64, lat: float64}   (the centres)
                   output: {cid, lon, lat, n: int64, density: float64}
geo_kde_sum        input:  {cid: any, d: float64, w: float64}      (a centre, the distance to a point, its weight)
                   output: {cid, n: int64, density: float64}
geo_kde_bandwidth  input:  {g: any, lon: float64, lat: float64}
                   output: {g, n, sigma: float64, h: float64}
```

Library: `geo-points.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` and
`geo-stats.spq`); the layer of `geo_kde` is prepared by [geo_prepare_knn](geo_knn.md).  Equivalents in R:
`spatstat.explore::density.ppp(X, sigma, kernel = "quartic", edge = FALSE)`, `bw.scott.iso`, `stats::bw.nrd0`.
PostGIS has no kernel density (`ST_InterpolateRaster` interpolates values, it does not estimate a density).

## At a Glance

| | |
|---|---|
| Units | `<h>`: metres; `density`: points per km²; `d` of `geo_kde_sum`: metres; `sigma` and `h` of `geo_kde_bandwidth`: the units of `<srid>` (metres in a projection) |
| Coordinate assumption | `geo_kde`: longitude and latitude, geodesic distances on the ellipsoid; `geo_kde_bandwidth`: in the plane of `<srid>` |
| Edge cases | a centre with no point within `<h>`: density 0; in `geo_kde_sum`, a distance null, negative or not a number, or a weight not a number: an error row, left out; `geo_kde_bandwidth` with fewer than 2 points: an error |
| Limitations | no edge correction: near the edge of the region, the density is lower than if the points went on beyond it; the bandwidth rules aim at one smooth bump, and blur clustered points |
| How to read the result | a density is a smoothed count: its map depends on `<h>` as much as on the points, so choose the one that tells the story without inventing it |
| Related | [geo_knn](geo_knn.md) to prepare the layer, [geo_hex](geo_hex.md) for centres, [Point Patterns](../statistiques/points.md) |

## Description

The density at a centre is the sum, over the points within `<h>` metres, of the quartic kernel (Silverman's
biweight in two dimensions):

```
K(d) = 3 / (π h²) × (1 - d² / h²)²   for d < h, 0 beyond
```

in points per km².  Each point adds a bump of volume 1, highest at the point and 0 at `<h>`: the densities of a
fine grid of centres sum, times the cell area, to the number of points (less what falls outside the grid).  The
distances are geodesic, on the ellipsoid.  There is no edge correction: near the edge of the region, the density
is lower than it would be if the points went on beyond it.

**`geo_kde <layer>, <h>`** gives the density at each centre: the points come from the grid of `geo_knn_points`,
the cells around each centre at the level of `<h>`.  A centre with no point within `<h>` gets 0.  The centres are
any points: the centres of [hexagons](geo_hex.md) or of [squares](../functions/st_points.md#geo_square_grid), the
points themselves, addresses.

**`geo_kde_sum <h>`** is the sum itself, on rows `{cid, d, w}` given by the caller: a weighted density (each point
counted `w` times), or distances from another source.  A distance that is null, negative or not a number, or a
weight that is not a number, gives an error row, left out; `<h>` must be a number above 0.

The kernel is spatstat's `"quartic"` kernel: spatstat's `sigma` is the standard deviation of the kernel, and the
support of the quartic kernel of standard deviation σ is `h = 2 √2 σ` (`density.ppp(X, sigma = h / (2 * sqrt(2)),
kernel = "quartic")`).

**`geo_kde_bandwidth <srid>, <method>`** gives a bandwidth per group from the spread of the points, in the plane
of `<srid>` (see [geo_mean_center](geo_centrography.md)): `sigma` by Scott's rule (`"scott"`: `bw.scott.iso`,
the geometric mean of the standard deviations of x and y times n^-1/6) or Silverman's (`"silverman"`: `bw.nrd0`
on each axis, 0.9 min(sd, IQR / 1.34) n^-1/5, then their geometric mean), and `h = 2 √2 sigma`, the support of the
quartic kernel with that standard deviation.  A group of fewer than 2 points gives an error,
`geo_kde_bandwidth: fewer than 2 points`, for that group.  These rules aim at one smooth bump; for clustered points they give a
large `h` that blurs the clusters: try smaller values, and choose the one whose map tells the story without
inventing it.

## Examples

---

```mdtest-input lieux.json
{"tid":1,"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118,"w":3}
{"tid":2,"nom":"Parlement","lon":-71.2141,"lat":46.8087,"w":2}
{"tid":3,"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173,"w":2}
{"tid":4,"nom":"Musée des beaux-arts","lon":-71.2245,"lat":46.8008,"w":1}
{"tid":5,"nom":"Université Laval","lon":-71.2757,"lat":46.7818,"w":5}
{"tid":6,"nom":"Aéroport","lon":-71.3933,"lat":46.7911,"w":1}
{"tid":7,"nom":"Limoilou","lon":-71.2280,"lat":46.8300,"w":2}
{"tid":8,"nom":"Sainte-Foy","lon":-71.2900,"lat":46.7700,"w":2}
{"tid":9,"nom":"Charlesbourg","lon":-71.2700,"lat":46.8600,"w":2}
{"tid":10,"nom":"Beauport","lon":-71.1900,"lat":46.8600,"w":2}
{"tid":11,"nom":"Lévis","lon":-71.1800,"lat":46.8000,"w":3}
{"tid":12,"nom":"Saint-Augustin","lon":-71.4500,"lat":46.7400,"w":1}
```

The bandwidths of the twelve places by the two rules:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'scott' | values {method:'scott', sigma:round(sigma), h:round(h)}" ~/lieux.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'silverman' | values {method:'silverman', sigma:round(sigma), h:round(h)}" ~/lieux.json
```
```mdtest-output
{method:"scott",sigma:3210.,h:9079.}
{method:"silverman",sigma:1649.,h:4665.}
```

---

Prepare the places as a layer of a database, then the density at the centres of squares of 0.01 degree over the
city, h = 3 km; the three densest:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {geometry:{type:'Polygon',coordinates:[[[-71.46,46.73],[-71.17,46.73],[-71.17,46.87],[-71.46,46.87],[-71.46,46.73]]]}} | geo_square_grid 0.01 | values {cid:f'{i} {j}', lon:(i + 0.5) * 0.01, lat:(j + 0.5) * 0.01} | geo_kde 'lieux', 3000.0 | sort -r density | head 3 | values {cid, n, density:round(density * 1000) / 1000}"
```
```mdtest-output
{cid:"-7122 4681",n:5,density:0.373}
{cid:"-7122 4680",n:6,density:0.343}
{cid:"-7123 4681",n:5,density:0.333}
```

The square centred on (-71.215, 46.815), by the Parliament and the station, has five places within 3 km and a density
of 0.37 per km²; the twelve places spread evenly over the city's 485 km² would give 0.025.  `cid` is the column and
row of the square (`i` and `j` of geo_square_grid).

---

A weighted density with `geo_kde_sum`: the distances from one centre to the places, each place counted with its
weight:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from lieux | values {cid:'parlement', d:geo_geodesic(-71.2141, 46.8087, lon, lat), w:w * 1.0} | geo_kde_sum 3000.0 | values {cid, n, density:round(density * 1000) / 1000}"
```
```mdtest-output
{cid:"parlement",n:6,density:0.76}
```

The places near the Parliament weigh 2 or 3: the weighted density, 0.76 per km², is about twice the unweighted one.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of Montréal in hexagons of 0.25 km²: the density of shops is highest, over 200 per km², around Plaza Saint-Hubert and on the Plateau, high in the city centre, along the main streets of the east and in the shopping centres of the West Island](../../images/map-kde-shops.svg)

> Map data from OpenStreetMap, © OpenStreetMap contributors, available under the Open Database License (ODbL) 1.0 —
> <https://www.openstreetmap.org/copyright>. Extracted 2026-12-25. Shop (`shop=*`) locations aggregated (binned into
> hexagons of 0.01 km²) for kernel density estimation and clustering. The derived dataset in `data/osm/` is licensed
> under the ODbL 1.0 (<https://opendatacommons.org/licenses/odbl/1-0/>).<br>
> Basemap: Ville de Montréal open data — *Limites administratives de l'agglomération de Montréal (arrondissements et
> villes liées)* and *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0
> (<https://creativecommons.org/licenses/by/4.0/>), accessed 2026-12-25; modified for display; not endorsed by the
> Ville de Montréal.

The shops follow the commercial streets: the densest area is Plaza Saint-Hubert and the Plateau, ahead of the city
centre; elsewhere, islands of density mark the shopping centres.  To outline these groups as clusters rather than a
surface, see [geo_dbscan](geo_dbscan.md).

**How the map is made.**  The shops of OpenStreetMap (`shop=*`, nodes and ways) are counted per hexagon of 0.01 km²,
about 60 m a side ([data/osm](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/osm), no
name, no identifier); each count goes back as that many points at the centre of its hexagon, a shift of at most 62 m
beside a bandwidth of 1 km.  The densities are computed at the centres of the hexagons of 0.25 km² on land.  The
script [kde.sh](../../scripts/maps/kde.sh) draws the map from the data.

The density at Plaza Saint-Hubert with h = 500 m, from the 37 small hexagons within 520 m of it (288 shops): every
shop within 500 m is in the extract, so the value is the one of the whole data.  The example also reads `geo-hex.spq`:

```mdtest-input shops01.json
{"id":1,"c":-3717,"r":1996,"n":1}
{"id":2,"c":-3717,"r":1997,"n":2}
{"id":3,"c":-3716,"r":1992,"n":1}
{"id":4,"c":-3716,"r":1994,"n":9}
{"id":5,"c":-3716,"r":1995,"n":2}
{"id":6,"c":-3716,"r":1997,"n":22}
{"id":7,"c":-3716,"r":1998,"n":20}
{"id":8,"c":-3715,"r":1990,"n":5}
{"id":9,"c":-3715,"r":1991,"n":1}
{"id":10,"c":-3715,"r":1996,"n":4}
{"id":11,"c":-3715,"r":1997,"n":15}
{"id":12,"c":-3714,"r":1993,"n":3}
{"id":13,"c":-3714,"r":1995,"n":24}
{"id":14,"c":-3714,"r":1996,"n":20}
{"id":15,"c":-3714,"r":1999,"n":1}
{"id":16,"c":-3713,"r":1991,"n":1}
{"id":17,"c":-3713,"r":1993,"n":1}
{"id":18,"c":-3713,"r":1995,"n":20}
{"id":19,"c":-3713,"r":1999,"n":9}
{"id":20,"c":-3713,"r":2000,"n":1}
{"id":21,"c":-3712,"r":1993,"n":4}
{"id":22,"c":-3712,"r":1994,"n":24}
{"id":23,"c":-3712,"r":1995,"n":2}
{"id":24,"c":-3712,"r":2000,"n":2}
{"id":25,"c":-3711,"r":1990,"n":2}
{"id":26,"c":-3711,"r":1991,"n":5}
{"id":27,"c":-3711,"r":1993,"n":25}
{"id":28,"c":-3711,"r":1994,"n":9}
{"id":29,"c":-3711,"r":1996,"n":4}
{"id":30,"c":-3711,"r":1997,"n":2}
{"id":31,"c":-3710,"r":1992,"n":14}
{"id":32,"c":-3710,"r":1993,"n":6}
{"id":33,"c":-3710,"r":1998,"n":2}
{"id":34,"c":-3710,"r":1999,"n":1}
{"id":35,"c":-3709,"r":1992,"n":16}
{"id":36,"c":-3709,"r":1994,"n":3}
{"id":37,"c":-3709,"r":1995,"n":5}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby c shops01
super db -attach ~/lake load -q -use shops01 ~/shops01.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-hex.spq -o /dev/null -c "from shops01 | unnest k:=GEO_SEQ[0:n] with id, c, r | values {p:geo_hex_center(c, r, 0.01), tid:id * 1000 + k} | values {layer:'shops', tid, lon:p[0], lat:p[1]} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  values {cid:'Plaza Saint-Hubert', lon:-73.607, lat:45.538}
  | geo_kde 'shops', 500.0 | values {cid, n, density:round(density)}"
```
```mdtest-output
{cid:"Plaza Saint-Hubert",n:278,density:501.}
```

278 shops lie within 500 m; with h = 500 m the density is 501 per km², against 290 with the 1 km of the map: a
smaller bandwidth gives a sharper, higher peak.

### Counts in Hexagons or a Kernel Density?

The same shops, counted in hexagons of 0.25 km² on the page of [geo_hex_bin](geo_hex.md#common-uses), put downtown
first (190 shops in the hexagon around Sainte-Catherine Street, 137 in that of Plaza Saint-Hubert); the kernel
density of the map above puts Plaza Saint-Hubert and the Plateau ahead of the city centre.  The two maps do not
contradict each other: they answer at two scales.
- A hexagon counts the shops inside its edges, and nothing else: a dense strip that fills one cell wins, and a
  shop on the other side of an edge counts for the neighbour.  The answer depends on the size of the cells, and on
  where the grid falls.
- A kernel adds the shops of the whole neighbourhood, each weighted by its distance, up to `h`: an area of many
  commercial streets close together wins over a narrow peak.  The answer depends on the bandwidth: at Plaza
  Saint-Hubert, 501 per km² with h = 500 m, 290 with h = 1 km.

The same shops in the centre of the city, with three bandwidths:

![Three maps of the centre of Montréal, the kernel density of the same shops with h = 250 m, 1 km and 3 km: at 250 m, many sharp spots, the densest downtown (1,352 shops per km²); at 1 km, broader areas, the densest at Plaza Saint-Hubert (299 per km²); at 3 km, one smooth bump between the two (113 per km²)](../../images/maps/kde-bandwidths-montreal.svg)

<small>Map data from OpenStreetMap, © OpenStreetMap contributors, available under the Open Database License (ODbL) 1.0 — https://www.openstreetmap.org/copyright. Extracted 2026-12-25. The derived dataset in `data/osm/` is licensed under the ODbL 1.0 (https://opendatacommons.org/licenses/odbl/1-0/).</small><br>
<small>Limits: Ville de Montréal open data, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified for display; not endorsed by the Ville de Montréal.</small>

What to look at: the densest place moves with the bandwidth, from downtown (250 m) to Plaza Saint-Hubert (1 km) to
a point between them (3 km), and the peak falls from 1,352 to 113 shops per km².  A small bandwidth shows streets
and blocks; a large one, districts.  The script [kde-bandwidths.sh](../../scripts/maps/kde-bandwidths.sh) draws the
figure from the data.

Neither is "the" density.  Before concluding where activity concentrates, compute the map at two or three cell
sizes or bandwidths, and keep the conclusions that hold at all of them.

---

Use a kernel density to turn points into a smooth surface: where contaminated sites are dense, in sites per km².
Read `density` as a count per km² smoothed over `h` metres; a larger `h` gives a smoother, flatter map.

Made-up points in Québec City, in a window of 0.15° by 0.1° (about 11 km by 11 km): 20 contaminated sites, 12 of them
grouped around the old industrial area of Saint-Roch (near -71.225, 46.815), and 20 other buildings spread at random:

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

Load the sites and prepare them as the layer `sites`:

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby tid sites
super db -attach ~/lake load -q -use sites ~/sites.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from sites | where kind == 'site' | values {layer:'sites', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -s -c "from sites | where kind == 'site' | count()"
```
```mdtest-output
20
```

---

**How dense are the sites in three neighbourhoods?**  The density at a point of each, with `h` = 1,500 m:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  values {cid:'Saint-Roch', lon:-71.225, lat:46.815}, {cid:'Sillery', lon:-71.25, lat:46.775}, {cid:'Charlesbourg', lon:-71.27, lat:46.855}
  | geo_kde 'sites', 1500.0 | values {cid, n, density:round(density * 100) / 100}"
```
```mdtest-output
{cid:"Charlesbourg",n:0,density:0.}
{cid:"Saint-Roch",n:12,density:4.41}
{cid:"Sillery",n:0,density:0.}
```

Saint-Roch has many sites within 1.5 km; the others few or none.  For a map, take as centres those of [hexagons](geo_hex.md) or of a [square grid](../functions/st_points.md#geo_square_grid).

---

**Choose a bandwidth.**  Scott's rule from the spread of the sites, a starting point to compare with smaller values:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "where kind == 'site' | values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'scott' | values {n, h:round(h)}" ~/sites.json
```
```mdtest-output
{n:20,h:3228.}
```

With a dense cluster and scattered points, the rule gives a large `h` (3.2 km) that blurs Saint-Roch: try 1,000 to 1,500 m.

---

**A weighted density**, each site counted by its area in hectares (made up), around Saint-Roch:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "where kind == 'site' | values {cid:'Saint-Roch', d:geo_geodesic(-71.225, 46.815, lon, lat), w:1.0 + tid % 3} | geo_kde_sum 1500.0 | values {cid, n, ha_per_km2:round(density * 100) / 100}" ~/sites.json
```
```mdtest-output
{cid:"Saint-Roch",n:12,ha_per_km2:8.74}
```
