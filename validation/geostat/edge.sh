#!/bin/sh
# shellcheck disable=SC2086  # $L is split on purpose (super -I options)
# usage: sh validation/geostat/edge.sh WORKDIR   (prints one line per case; validate.sh compares them with
# expected-edge.sup)
# Edge cases of lib/geo-stats.spq and lib/geo-points.spq: null values, variance 0, islands, a single point, empty
# input, ids of the weights missing from the values, bad parameters, PostGIS's special cases.
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
L="-I lib/geo.spq -I lib/geo-rel.spq -I lib/geo-knn.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-stats.spq -I lib/geo-points.spq"
T=$1/edge
rm -rf "$T"; mkdir -p "$T"
A="-attach $T/lake"
$S db init -q "$T/lake" > /dev/null
for t in "wid geo_weights" "key geo_knn_points" "key geo_knn_counts"; do $S db create $A -q -orderby $t; done
# a chain 1-2-3-4-5-6 (both directions), 7 an island, and a pair (8, 99) whose 99 has no value
for p in "1 2" "2 3" "3 4" "4 5" "5 6" "8 99"; do
  set -- $p
  echo "{wid:\"c\",i:$1,j:$2,w:1.}"; echo "{wid:\"c\",i:$2,j:$1,w:1.}"
done > "$T/w.sup"
# a row whose weights are all 0
echo '{wid:"z",i:1,j:2,w:0.}' >> "$T/w.sup"
echo '{wid:"z",i:2,j:1,w:1.}' >> "$T/w.sup"
$S db $A load -q -use geo_weights "$T/w.sup"
c() { printf '%s\t' "$1"; shift; $S db $A $L -s -c "$@" 2>&1 | tr '\n' ' ' | sed 's/ *$//'; echo; }
V='values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:4,v:3.},{id:5,v:6.},{id:6,v:5.},{id:7,v:9.},{id:8,v:2.}'
c "lag: island 7 gives 0, 8's neighbour 99 has no value" "$V | geo_spatial_lag 'c' | values {id, lag, nn}"
c "lag: a null and a string value" "values {id:1,v:null},{id:2,v:'a'},{id:3,v:4} | geo_spatial_lag 'c'"
c "lag: row of zero weights after geo_weights_row" "from geo_weights | where wid == 'z' | geo_weights_row | sort i"
c "moran: island 7 and 8 (no neighbour among the values): n 6" "$V | geo_moran 'c' | values {n, n_islands, I:round(I * 1e9) / 1e9}"
c "moran: a null value is left out, given back as an error" "$V, {id:9,v:null} | geo_moran 'c' | values is_error(this) ? this : {n}"
c "moran: variance 0" "values {id:1,v:3.},{id:2,v:3.},{id:3,v:3.},{id:4,v:3.},{id:5,v:3.},{id:6,v:3.} | geo_moran 'c'"
c "moran: fewer than 4 ids with a neighbour" "values {id:1,v:1.},{id:2,v:2.},{id:3,v:4.},{id:7,v:5.} | geo_moran 'c'"
c "moran: no value" "values {id:1,v:1.} | where false | geo_moran 'c'"
c "moran: unknown weights" "$V | geo_moran 'nothing'"
c "lisa: the island 7" "$V | geo_lisa 'c' | where id == 7"
c "lisa: variance 0" "values {id:1,v:3.},{id:2,v:3.} | geo_lisa 'c'"
c "gi: the island 7 (z and p null)" "$V | geo_gi 'c' | where id == 7"
c "gi_star: the island 7 (itself only)" "$V | geo_gi_star 'c' | where id == 7 | values {id, g:round(g * 1e9) / 1e9, z:round(z * 1e9) / 1e9}"
c "eb: pop 0, events < 0, null" "values {id:1,events:1,pop:0},{id:2,events:-1,pop:10},{id:3,events:null,pop:10} | geo_eb_rate 'c'"
c "eb: no event at all (0 / 0 local: NaN, as R)" "values {id:1,events:0,pop:10},{id:2,events:0,pop:20} | geo_eb_rate 'c'"
c "contig: null, a line, an empty polygon" "values {id:1,geometry:null},{id:2,geometry:{type:'LineString',coordinates:[[0.,0.],[1.,1.]]}},{id:3,geometry:{type:'Polygon',coordinates:[]}} | geo_weights_contig 'x', true"
c "dist: D1 > D2" "values {pid:1,lon:0.,lat:0.} | geo_weights_dist 'x', 'k', 2000.0, 1000.0, 0.0"
$S db $A $L -o /dev/null -c "values {layer:'k',tid:1,lon:-71.0,lat:46.0},{layer:'k',tid:2,lon:-71.0,lat:46.0},{layer:'k',tid:3,lon:-71.01,lat:46.0} | geo_prepare_knn"
c "dist: two points at the same place, inverse distance" "values {pid:1,lon:-71.0,lat:46.0},{pid:2,lon:-71.0,lat:46.0},{pid:3,lon:-71.01,lat:46.0} | geo_weights_dist 'x', 'k', 0.0, 2000.0, 1.0 | values {i, j, w:is_error(w) ? w : round(w * 1e9) / 1e9}"
c "dist: binary" "values {pid:1,lon:-71.0,lat:46.0},{pid:3,lon:-71.01,lat:46.0} | geo_weights_dist 'x', 'k', 0.0, 2000.0, 0.0"
c "knn: k larger than the layer" "values {pid:1,lon:-71.0,lat:46.0} | geo_weights_knn 'x', 'k', 5"
P='values {g:0,lon:-71.,lat:46.,w:1.}'
c "mean_center: one point" "$P | geo_mean_center 32198 | values {n, lon:round(lon * 1e9) / 1e9, lat:round(lat * 1e9) / 1e9}"
c "mean_center: weights summing to 0, a null coordinate, a negative weight" "values {g:0,lon:-71.,lat:46.,w:0.},{g:1,lon:null,lat:46.,w:1.},{g:2,lon:-71.,lat:46.,w:-1.} | geo_mean_center 32198"
c "mean_center: unknown SRID" "$P | geo_mean_center 1234"
c "mean_center: two groups" "values {g:'a',lon:-71.,lat:46.,w:1.},{g:'b',lon:-72.,lat:47.,w:1.},{g:'a',lon:-71.2,lat:46.2,w:3.} | geo_mean_center 4326 | values {g, n, w_sum, x, y}"
c "std_distance: two points" "values {g:0,lon:-71.,lat:46.,w:1.},{g:0,lon:-71.1,lat:46.,w:1.} | geo_std_distance 32198"
c "std_ellipse: three points on a line of latitude in degrees (Σx'y' = 0: theta 90)" "values {g:0,lon:-71.,lat:46.,w:1.},{g:0,lon:-72.,lat:46.,w:1.},{g:0,lon:-73.,lat:46.,w:1.} | geo_std_ellipse 4326 | values {theta, sigma_x, sigma_y, major}"
c "bandwidth: one point" "$P | geo_kde_bandwidth 32198, 'scott'"
c "bandwidth: an unknown method" "values {g:0,lon:-71.,lat:46.},{g:0,lon:-71.1,lat:46.} | geo_kde_bandwidth 32198, 'nrd'"
c "kde_sum: h 0" "values {cid:1,d:1.,w:1.} | geo_kde_sum 0.0"
c "kde_sum: a null distance" "values {cid:1,d:null,w:1.} | geo_kde_sum 100.0"
c "kde: a centre with no point within h" "values {cid:1,lon:-60.,lat:50.} | geo_kde 'k', 1000.0"
c "kde: at a point, h 1 km (3 / π per km², twice: two points there, one at 776 m)" "values {cid:1,lon:-71.,lat:46.} | geo_kde 'k', 1000.0 | values {n, density:round(density * 1e9) / 1e9}"
c "clark_evans: one point" "values {d:1.} | geo_clark_evans 1.0, 4.0"
c "clark_evans: area 0" "values {d:1.},{d:2.} | geo_clark_evans 0.0, 4.0"
c "clark_evans: no perimeter (no Donnelly correction)" "values {d:1.},{d:2.} | geo_clark_evans 100.0, null | values {n, r, r_donnelly}"
c "median: a Point, an empty MultiPoint, a line" "values st_geometricmedian({type:'Point',coordinates:[1.,2.]}, null, 10, false), st_geometricmedian({type:'MultiPoint',coordinates:[]}, null, 10, false), st_geometricmedian({type:'LineString',coordinates:[[0.,0.],[1.,1.]]}, null, 10, false)"
c "median: negative weight, all weights 0, a weight missing" "values geo_geometric_median({type:'MultiPoint',coordinates:[[0.,0.],[1.,1.]]}, [1.,-1.], null, 10, false), geo_geometric_median({type:'MultiPoint',coordinates:[[0.,0.],[1.,1.]]}, [0.,0.], null, 10, false), geo_geometric_median({type:'MultiPoint',coordinates:[[0.,0.],[1.,1.]]}, [1.], null, 10, false)"
c "median: no convergence in 1 step, fail true then false" "values st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, 1e-12, 1, true), st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, 1e-12, 1, false)"
c "median: max_iter beyond 1,000; a negative tolerance" "values st_geometricmedian({type:'MultiPoint',coordinates:[[0,0]]}, null, 1001, false), st_geometricmedian({type:'MultiPoint',coordinates:[[0,0]]}, -1.0, 10, false)"
c "square_grid: size 0 (no row)" "values {geometry:{type:'Point',coordinates:[0.5,0.5]}} | geo_square_grid 0.0 | count()"
c "square_grid: an empty geometry (no row)" "values {geometry:{type:'MultiPoint',coordinates:[]}} | geo_square_grid 1.0 | count()"
c "square_grid: a point on a grid line, negative coordinates" "values {geometry:{type:'Point',coordinates:[-1.0,-0.5]}} | geo_square_grid 1.0 | values {i, j, cell}"
G="{type:'Polygon',coordinates:[[[-71.,46.],[-70.,46.],[-71.,47.],[-71.,46.]]]}"
c "generatepoints: seed 0, npoints 0, a line" "values st_generatepoints($G, 3, 0), st_generatepoints($G, 0, 1), st_generatepoints({type:'LineString',coordinates:[[0.,0.],[1.,1.]]}, 3, 1)"
c "generatepoints: the same seed twice, another seed" "values st_generatepoints($G, 50, 7) == st_generatepoints($G, 50, 7), st_generatepoints($G, 50, 7) == st_generatepoints($G, 50, 8)"
c "generatepoints: 2,000 points, all inside, count" "values st_generatepoints($G, 2000, 3) | unnest coordinates | values {inside:this[0] + this[1] <= -24.0 + 1e-12 and this[0] >= -71. and this[1] >= 46.} | aggregate n:=count() by inside"
c "generatepoints: a square with a hole of half its area, 1,000 points (none in the hole)" "values st_generatepoints({type:'Polygon',coordinates:[[[0.,0.],[2.,0.],[2.,2.],[0.,2.],[0.,0.]],[[0.29289,0.29289],[1.70711,0.29289],[1.70711,1.70711],[0.29289,1.70711],[0.29289,0.29289]]]}, 1000, 5) | unnest coordinates | values {hole:this[0] > 0.29289 and this[0] < 1.70711 and this[1] > 0.29289 and this[1] < 1.70711} | aggregate n:=count() by hole"
c "norm: null and NaN" "values geo_norm_sf(null), geo_norm_cdf(0.0 / 0.0), geo_norm_p2(0.0)"
