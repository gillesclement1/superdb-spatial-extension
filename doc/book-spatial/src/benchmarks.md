# Benchmarks

The times and memory measured for some functions and operators, moved here from their pages.  They are observed
figures, not guarantees: each was measured once, on a developer's machine, with the SuperDB build of its day; the
machine, its memory and the exact versions were not recorded.  Read them as orders of magnitude, and as a
comparison with the tool named in the same measure (run on the same machine), not as a prediction for other data or
hardware.  The accuracy checks stay on the pages of the functions, with the validation scripts that repeat them.

<a id="st_affine"></a>
## Affine, Grid and Clip

From [Affine, Grid and Clip](super-sql/functions/st_affine.md).

On the 1 334 municipalities of Québec ten times (3.1 million positions), `st_translate`, `st_scale`, `st_rotate` and
`st_affine` take about 2.3 s, `st_snaptogrid` 5.7 s and `st_clipbybox2d` 11 s (SpatiaLite: 0.2–2.5 s).

<a id="st_closest"></a>
## Sphere Distance and Closest Point

From [Sphere Distance and Closest Point](super-sql/functions/st_closest.md).

On 50 000 points, each against a municipal boundary of about 230 edges, `st_distancesphere` took 11.5 s
(SpatiaLite's planar `ST_Distance`: 0.4 s), `st_closestpoint` and `st_shortestline` 19 s (SpatiaLite's planar
functions: 2.2 s).

`st_distancesphere` of two points: 1 million pairs in 2 s, about 5× DuckDB's `ST_Distance_Sphere` once SuperDB's
start-up is taken off.

<a id="st_compare"></a>
## Comparing Two Geometries

From [Comparing Two Geometries](super-sql/functions/st_compare.md).

`geo-frechet.sh` on two lines of 700 and 650 positions: 15 s.

<a id="st_formats"></a>
## WKT, SVG, KML, GML, Geohash

From [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md).

`st_geomfromtext`: 13 340 multipolygons of 3.1 million positions in 25 s (SpatiaLite's `GeomFromText`: 8.7 s);
1.6 GB of memory at the peak for those 13 340 (SpatiaLite: 61 MB), 249 MB for the 1 334 municipalities of Québec.

`st_assvg`: the absolute form, 13 340 multipolygons in 3.8 s (SpatiaLite: 0.9 s); the relative form
(`st_assvg_opts(g, 1, n)`), 9.2 s and 860 MB at the peak for the same layer (SpatiaLite: 0.9 s, 240 MB).

`st_geohash`: 1 million points in 5.4 s (SpatiaLite's `GeoHash`: 0.8 s).  `st_pointfromgeohash`: about 3.8 s for
1 million hashes of 7 characters.

<a id="st_lines"></a>
## Lines

From [Lines](super-sql/functions/st_lines.md).

`geo-subdivide.sh` on 20 random star-shaped polygons of 200 to 2 000 positions, with `M` = 64 (3 165 pieces): 25 s.

<a id="st_linear_referencing"></a>
## Linear Referencing

From [Linear Referencing](super-sql/functions/st_linear_referencing.md).

On 13 340 lines (the outer rings of the 1 334 municipalities of Québec, ten times), `st_lineinterpolatepoint` took
8.6 s and `st_linesubstring` 9.5 s, against 0.46 s for DuckDB to compute the geodesic lengths alone
(`ST_Length_Spheroid`) and 0.2–0.4 s for SpatiaLite's planar functions.

<a id="geo_dbscan"></a>
## geo_dbscan, geo_cluster_within

From [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md).

Memory: about 3 KB a point a round (1.2 GB for 15 000 restaurants at 300 m).

<a id="geo_geocode"></a>
## Geocoding

From [Geocoding](super-sql/operators/geo_geocode.md).

About 1.5 s for the 3,000 addresses of the test against the RQA.
