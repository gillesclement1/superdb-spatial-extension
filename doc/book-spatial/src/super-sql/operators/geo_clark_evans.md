# geo_clark_evans

*Operator*

Clark and Evans' nearest-neighbour index: are the points closer to each other than chance would put them?

## Synopsis

```
geo_clark_evans <area>, <perimeter>
```
```
input:   {d: float64}     (for each point, the distance in metres to its nearest neighbour)
output:  {n, d_obs, d_exp, r, z, p, r_donnelly, z_donnelly, p_donnelly}     (one row)
```

Library: `geo-points.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` and
`geo-stats.spq`).  Equivalent in R: `spatstat.explore::clarkevans.test(X, correction = "none" | "Donnelly",
alternative = "two.sided")` (asymptotic test).  No equivalent in PostGIS.

## At a Glance

| | |
|---|---|
| Units | `d`, `d_obs`, `d_exp`, `<perimeter>`: metres; `<area>`: m²; `r`: no unit; `z`: a z-score; `p`: two-sided |
| Coordinate assumption | the distances as given: geodesic from [geo_knn_others](geo_knn.md), or any other source; spatstat's, planar, differ by the scale of the projection |
| Edge cases | duplicate points give distances of 0, which pull `r` down; fewer than 2 distances, or an area not above 0: an error; a distance null, negative or not a number: an error row, left out; `<perimeter>` null: the Donnelly columns are null |
| Limitations | Donnelly's correction was fitted on squares and rectangles: for a long or ragged region, it is an approximation |
| How to read the result | `r` below 1: clustered, near 1: random, above 1: regular (up to 2.15 for a hexagonal lattice).  The study area matters as much as the points: the same points in a larger region look more clustered |
| Related | [geo_kest](geo_kest.md) for every distance, [geo_quadrat_test](geo_quadrat_test.md), [Point Patterns](../statistiques/points.md) |

## Description

`d_obs` is the mean distance from each point to its nearest neighbour; `d_exp = 1 / (2 sqrt(n / A))` is its
expectation for n points placed at random (a Poisson process) in a region of area `<area>` m².  Their ratio `r` is
below 1 for clustered points, near 1 for random ones, above 1 for regular ones (up to 2.15 for a hexagonal
lattice).  The test: `z = (r - 1) / se`, with `se = sqrt((4 - π) A / (4π)) / n / d_exp`, `p` two-sided.

Points near the edge of the region have their neighbours cut off, which lengthens their distances.  Donnelly's
correction (1978) adds `(0.0514 + 0.0412 / sqrt(n)) P / n` to `d_exp`, `P` the perimeter `<perimeter>` in
metres; `r_donnelly`, `z_donnelly` and `p_donnelly` are null when `<perimeter>` is null.  spatstat offers it for
rectangles only; the formula was fitted on squares and rectangles: for a long or ragged region, it is an
approximation.

The distances come from [geo_knn_others](geo_knn.md) `<layer>, 1` (geodesic), or from any other source.  spatstat
measures them in the plane of a projection: on the 3,617 schools of Québec in Québec Lambert, the planar distances
differ from the geodesic ones by -0.7 % to +0.8 % (0.2 % on average), the scale of the projection.  Duplicate
points give distances of 0, which pull `r` down: they are clusters of one place.  The study area matters as much
as the points: the same points in a larger region look more clustered.  Fewer than 2 distances, or an area that is
not above 0, give an error; a distance that is null, negative or not a number, an error row, left out; a perimeter
must be null or a number of at least 0.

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

The twelve places of Québec City, in the 485 km² of the city:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_knn_others 'lieux', 1 | values {d} | geo_clark_evans 485.0e6, null | values {n, d_obs:round(d_obs), d_exp:round(d_exp), r:round(r * 1000) / 1000, z:round(z * 100) / 100, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:12,d_obs:2867.,d_exp:3179.,r:0.902,z:-0.65,p:0.5161}
```

The places are a little closer to each other than random places would be (r 0.90), but with twelve points the
difference is well within chance (p 0.52): the test cannot tell this pattern from a random one.

## Common uses

*Speed at scale: [Spatial statistics](../../benchmarks.md#statistics) in Benchmarks.*

![Map of a square of 1 km in the Plateau-Mont-Royal with its 3,695 public trees as dots: lines of street trees along a diagonal grid of streets and a dense cloud in Parc La Fontaine; beside it, the curve of L(r) minus r, just below 0 under 6 m, then above 0 and rising to 17 m at 150 m; Clark-Evans R 0.92](../../images/maps/trees-plateau-montreal.svg)

<small>Contains data from Ville de Montréal, "Arbres publics sur le territoire de la Ville", Données ouvertes de la Ville de Montréal, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Subset and attributes removed by the authors. Not endorsed by the Ville de Montréal. Accessed 2026-12-25.</small>

The 3 695 public trees of a square kilometre of the Plateau-Mont-Royal are closer to each other than random trees
would be: Clark-Evans R is 0.92 with Donnelly's correction for the edge (7.6 m to the nearest tree on average, 8.3
m expected at random, p < 0.001).  R says "a little clustered" and nothing about scale; Ripley's L
([geo_kest](geo_kest.md)) says more.  L(r) − r is just below 0 under 6 m: trees are rarely planted closer than
that, the spacing of street trees.  Above, it is positive and keeps rising up to 150 m: the trees line the streets
and fill Parc La Fontaine, and leave the blocks between them empty.

**How the map is made.**  The inventory of the Ville de Montréal holds the trees of the boroughs on its system; that
of the Plateau-Mont-Royal includes the trees of streets and of parks ("État de l'inventaire"), which a nearest
neighbour index needs: a partial inventory would look clustered.  Only their coordinates are kept, for a square of 1
km² of Québec Lambert inside the borough
([data/montreal/trees-plateau.jsonl](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/montreal)).
The distances to the nearest tree come from [geo_knn_others](geo_knn.md); the square is the window, of area 1 km²
and perimeter 4 km, for both Clark-Evans and K, whose isotropic correction (`l_iso`) is drawn.  The script
[trees-ce.sh](../../scripts/maps/trees-ce.sh) draws the card from the data, in SuperSQL only (`sh
doc/book-spatial/src/scripts/maps/trees-ce.sh data map.svg` at the root of the repository);
[fetch-stats.sh](../../scripts/maps/fetch-stats.sh) downloads the sources and rebuilds the data.

The same index in a square of 300 m of streets, at the south-west corner of the map (x from -396900, y from 183600
in Québec Lambert), area 0.09 km² and perimeter 1.2 km:

```mdtest-command dir=lib
super db init -q ~/lake5
for t in "key geo_knn_points" "key geo_knn_counts" "tid trees"; do super db -attach ~/lake5 create -q -orderby $t; done
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -c "from '../../../../data/montreal/trees-plateau.jsonl'
  | values {tid:f'{lon} {lat}', lon, lat, p:st_transform(st_point(lon, lat), 4326, 32198).coordinates}
  | where p[0] >= -396900.0 and p[0] < -396600.0 and p[1] >= 183600.0 and p[1] < 183900.0 | values {tid, lon, lat}" | super db -attach ~/lake5 load -q -use trees -
super db -attach ~/lake5 -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from trees | values {layer:'trees', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake5 -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  from trees | values {pid:tid, lon, lat} | geo_knn_others 'trees', 1 | values {d} | geo_clark_evans 90000.0, 1200.0
  | values {n, d_obs:round(d_obs * 10) / 10, r_donnelly:round(r_donnelly * 100) / 100, p_donnelly:p_donnelly < 0.001}"
```
```mdtest-output
{n:117,d_obs:9.8,r_donnelly:0.68,p_donnelly:true}
```

Among streets only, the 117 trees are strongly clustered (R 0.68): they stand in lines, close to each other along
a street and far from those of the next one.  The same index in a square of 300 m of Parc La Fontaine (x from
-396300, y from 184100) gives R 1.06 for 572 trees: planted trees, spaced more evenly than at random.

---

Use the Clark-Evans ratio for a first answer to "are these points grouped?": `r` below 1 means points closer to
each other than at random (clustered), near 1 random, above 1 regularly spaced.  `p` says whether the difference
could be chance.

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

**Are contaminated sites clustered?**  Each site's distance to its nearest site, against the area of the window (about 127 km²):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_knn_others 'sites', 1
  | values {d} | geo_clark_evans 126.9e6, null
  | values {n, d_obs:round(d_obs), d_exp:round(d_exp), r:round(r * 100) / 100, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:20,d_obs:770.,d_exp:1259.,r:0.61,p:0.0009}
```

The sites are about 1.6 times closer to each other than random sites would be (R = 0.61), and p is very small: they cluster.
