# The Two Packages

>[!WARNING]
> **Prototype 3.0**, for SuperDB with packages ([superdb/super#7807](https://github.com/superdb/super/pull/7807),
> not merged yet).  See [Installation](install.md).

In 3.0 the extension is two SuperSQL packages:

| Package | Directory | Import | Members |
|---|---|---|---|
| `spatial` | the root of the repository (`package.sup`, scripts in `lib/`) | `import spatial` | the whole library, one name per thing: 154 functions, 150 operators, 15 constants, 1 named query, 10 types |
| `postgis` | `postgis/` | `import postgis` (with `import spatial` to name types) | the 114 PostGIS names of 2.x (`st_area`, `st_contains`, …), each calling its `spatial` function |

## The `spatial` Package

Every member is named with the prefix of the package, and without the prefixes of 2.x (`st_`, `geo_`, `GEO_`):

| 2.x | 3.0 |
|---|---|
| `st_area(g)` | `spatial.area(g)` |
| `st_astext(g)` | `spatial.astext(g)` |
| `geo_knn 'layer', 3` | `spatial.knn 'layer', 3` |
| `geo_typed(g)` | `spatial.typed(g)` |
| `GEO_SEQ` | `spatial.SEQ` |
| `<Point>` | `<spatial.Point>` |

A few names do not follow the rule, because the short name was taken or would cause trouble:

| 2.x | 3.0 | Why |
|---|---|---|
| `geo_area` (operator) | `spatial.areas` | `area` is the function: functions and operators share one namespace |
| `st_split` | `spatial.split_geom` | `split` would hide SuperDB's built-in function, which the library calls |
| `st_collect`, `st_collect_array` | `spatial.collect_geom`, `spatial.collect_geom_array` | `collect` would hide SuperDB's built-in aggregate |
| `st_reverse` | `spatial.reverse_geom` | `reverse` would hide SuperDB's built-in function |
| `geo_kind` | `spatial.kindof` | `kind` would hide SuperDB's built-in function |
| `geo9_intersects` … `geo9_containsproperly` (10) | `spatial.im_intersects` … `spatial.im_containsproperly` | predicates on a DE-9IM matrix; the short name is the predicate on geometries (`spatial.intersects`) |
| `geo9_contacts`, `geo9_points`, `geo9_locate_points`, `geo9_nlocate_points` | `spatial.de9im_contacts`, `spatial.de9im_points`, `spatial.de9im_locate_points`, `spatial.de9im_nlocate_points` | the DE-9IM family; `spatial.contacts` is the operator of `spatial.relate` |
| `GEO_A`, `GEO_B`, `GEO_F` | `spatial.WGS84_A`, `spatial.WGS84_B`, `spatial.WGS84_F` | inside the package, a constant hides a field of the same name, and `A` and `B` are common field names |
| `GEO_SCALE` | `spatial.COORD_SCALE` | it would differ from `spatial.scale` by case only |

The names of the database tables that the operators fill (`geo_boxes`, `geo_bands`, `geo_cells`, …) do not change,
except two that were named after their operator: `geo_contacts` is now `contacts` and `geo9_contacts` is now
`de9im_contacts`.  The private names of the library (`_…`) stay as they are; they can be reached as `spatial._…`,
but they are not part of the interface.

### Types Are Named by the Package

A type declared in a package is named in results by the package's name: a typed point is now a `spatial.Point`,
and `typeof` gives `<"spatial.Point">`:

```mdtest-command
super -s -c "import spatial values spatial.typed({type:'Point',coordinates:[-71.2,46.8]})"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.2,46.8]}::spatial.Point
```

GeoJSON, WKT and WKB still name the kind without a prefix (`"Point"`).  Two consequences:
- Typed layers stored by 2.x (a type named `Point` without a prefix) are not `spatial.Point`: convert them to GeoJSON
  with 2.x (`geo_untyped`), or load them again, before reading them with 3.0.
- `super get -as` installs a package under another name, and its types then take that name: install `spatial` under
  its own name if your stored data names its types.

## The `postgis` Package

For PostGIS habits, and to move queries written for 2.x one step at a time, `postgis` keeps the `st_*` names.  Each
one is a function of one line that calls `spatial`:

```
fn st_area(a0): ( spatial.area(a0) )
```

Its cost is nil on the Rust engine.  A package does not re-export the types of another, so a query that uses
`postgis` and names a type imports `spatial` as well (or writes `<spatial.Point>`, which works without an import):

```mdtest-command
super -s -c "import postgis import spatial values postgis.st_astext(postgis.st_point(-71.2, 46.8)), typeof(postgis.st_point(0, 0)) == <spatial.Point>"
```
```mdtest-output
"POINT(-71.2 46.8)"
true
```

The operators (`geo_*`) and the other names of 2.x have no twin in `postgis`: use their `spatial` name.

## From 2.x Names to 3.0 Names

Every public name of 2.x and its name in 3.0, with its kind and the file that defines it:

| 2.x | 3.0 | Kind | File |
|---|---|---|---|
| `BBox` | `spatial.BBox` | type | `geo-types.spq` |
| `geo9_contacts` | `spatial.de9im_contacts` | operator | `geo-de9im.spq` |
| `geo9_contains` | `spatial.im_contains` | function | `geo-de9im.spq` |
| `geo9_containsproperly` | `spatial.im_containsproperly` | function | `geo-de9im.spq` |
| `geo9_coveredby` | `spatial.im_coveredby` | function | `geo-de9im.spq` |
| `geo9_covers` | `spatial.im_covers` | function | `geo-de9im.spq` |
| `geo9_disjoint` | `spatial.im_disjoint` | function | `geo-de9im.spq` |
| `geo9_equals` | `spatial.im_equals` | function | `geo-de9im.spq` |
| `geo9_intersects` | `spatial.im_intersects` | function | `geo-de9im.spq` |
| `geo9_locate_points` | `spatial.de9im_locate_points` | operator | `geo-de9im.spq` |
| `geo9_nlocate_points` | `spatial.de9im_nlocate_points` | operator | `geo-de9im.spq` |
| `geo9_overlaps` | `spatial.im_overlaps` | function | `geo-de9im.spq` |
| `geo9_points` | `spatial.de9im_points` | operator | `geo-de9im.spq` |
| `geo9_touches` | `spatial.im_touches` | function | `geo-de9im.spq` |
| `geo9_within` | `spatial.im_within` | function | `geo-de9im.spq` |
| `GEO_A` | `spatial.WGS84_A` | constant | `geo.spq` |
| `geo_address_key` | `spatial.address_key` | function | `geo-geocode.spq` |
| `geo_address_parse` | `spatial.address_parse` | function | `geo-geocode.spq` |
| `geo_area` | `spatial.areas` | operator | `geo.spq` |
| `GEO_AREA_BLOCK` | `spatial.AREA_BLOCK` | constant | `geo-area.spq` |
| `geo_area_shares` | `spatial.area_shares` | operator | `geo-area.spq` |
| `GEO_AREA_SLACK` | `spatial.AREA_SLACK` | constant | `geo-area.spq` |
| `GEO_AREA_SLACK_M2` | `spatial.AREA_SLACK_M2` | constant | `geo-area.spq` |
| `geo_asflatgeobuf` | `spatial.asflatgeobuf` | operator | `geo-formats.spq` |
| `geo_asmvt` | `spatial.asmvt` | operator | `geo-formats.spq` |
| `GEO_B` | `spatial.WGS84_B` | constant | `geo.spq` |
| `geo_bbox` | `spatial.bbox` | function | `geo.spq` |
| `geo_box_cells` | `spatial.box_cells` | operator | `geo.spq` |
| `geo_buffer_capsules` | `spatial.buffer_capsules` | operator | `geo-buffer.spq` |
| `geo_buffer_pieces` | `spatial.buffer_pieces` | operator | `geo-buffer.spq` |
| `geo_buffer_segments` | `spatial.buffer_segments` | operator | `geo-buffer.spq` |
| `geo_build_cancel` | `spatial.build_cancel` | operator | `geo-build.spq` |
| `geo_build_cut` | `spatial.build_cut` | operator | `geo-build.spq` |
| `geo_build_degenerate` | `spatial.build_degenerate` | operator | `geo-build-rec.spq` |
| `geo_build_lab_round` | `spatial.build_lab_round` | operator | `geo-build.spq` |
| `geo_build_polygons` | `spatial.build_polygons` | operator | `geo-build.spq` |
| `geo_build_rank_round` | `spatial.build_rank_round` | operator | `geo-build.spq` |
| `geo_build_rings` | `spatial.build_rings` | operator | `geo-build.spq` |
| `geo_build_rings_rec` | `spatial.build_rings_rec` | operator | `geo-build-rec.spq` |
| `geo_build_segments` | `spatial.build_segments` | operator | `geo-build.spq` |
| `geo_build_split` | `spatial.build_split` | operator | `geo-build.spq` |
| `geo_build_succ` | `spatial.build_succ` | operator | `geo-build.spq` |
| `geo_chisq_cdf` | `spatial.chisq_cdf` | function | `geo-stats.spq` |
| `geo_chisq_sf` | `spatial.chisq_sf` | function | `geo-stats.spq` |
| `geo_clark_evans` | `spatial.clark_evans` | operator | `geo-points.spq` |
| `geo_cluster_intersecting` | `spatial.cluster_intersecting` | operator | `geo-cluster.spq` |
| `geo_cluster_within` | `spatial.cluster_within` | operator | `geo-knn.spq` |
| `geo_components` | `spatial.components` | operator | `geo-cluster.spq` |
| `geo_concave_fill` | `spatial.concave_fill` | operator | `geo-concave.spq` |
| `geo_concave_rounds` | `spatial.concave_rounds` | operator | `geo-concave.spq` |
| `geo_concave_segments` | `spatial.concave_segments` | operator | `geo-concave.spq` |
| `geo_concave_start` | `spatial.concave_start` | operator | `geo-concave.spq` |
| `geo_contacts` | `spatial.contacts` | operator | `geo-rel.spq` |
| `geo_coords` | `spatial.coords` | function | `geo-types.spq` |
| `geo_crossings` | `spatial.crossings` | operator | `geo-area.spq` |
| `GEO_CS` | `spatial.CS` | constant | `geo-rel.spq` |
| `geo_dbscan` | `spatial.dbscan` | operator | `geo-knn.spq` |
| `geo_de9im` | `spatial.de9im` | operator | `geo-de9im.spq` |
| `geo_de9im_staged` | `spatial.de9im_staged` | operator | `geo-de9im.spq` |
| `geo_delaunay` | `spatial.delaunay` | operator | `geo-voronoi.spq` |
| `GEO_DP_BIG` | `spatial.DP_BIG` | constant | `geo-simplify.spq` |
| `GEO_DP_CELL` | `spatial.DP_CELL` | constant | `geo-simplify.spq` |
| `geo_dp_cells` | `spatial.dp_cells` | operator | `geo-simplify.spq` |
| `geo_dp_chains` | `spatial.dp_chains` | operator | `geo-simplify.spq` |
| `geo_dp_conflicts` | `spatial.dp_conflicts` | operator | `geo-simplify.spq` |
| `geo_dp_degrees` | `spatial.dp_degrees` | operator | `geo-simplify.spq` |
| `geo_dp_kept_points` | `spatial.dp_kept_points` | operator | `geo-simplify.spq` |
| `geo_dp_loops` | `spatial.dp_loops` | operator | `geo-simplify.spq` |
| `geo_dp_rebuild` | `spatial.dp_rebuild` | operator | `geo-simplify.spq` |
| `geo_dp_round` | `spatial.dp_round` | operator | `geo-simplify.spq` |
| `geo_dp_segments` | `spatial.dp_segments` | operator | `geo-simplify.spq` |
| `geo_dp_start` | `spatial.dp_start` | operator | `geo-simplify.spq` |
| `geo_dp_swallow` | `spatial.dp_swallow` | operator | `geo-simplify.spq` |
| `geo_dp_vertices` | `spatial.dp_vertices` | operator | `geo-simplify.spq` |
| `geo_eb_rate` | `spatial.eb_rate` | operator | `geo-stats.spq` |
| `geo_edge_area` | `spatial.edge_area` | function | `geo.spq` |
| `geo_edge_area_short` | `spatial.edge_area_short` | function | `geo.spq` |
| `geo_edge_rows` | `spatial.edge_rows` | operator | `geo.spq` |
| `geo_emerging_hotspots` | `spatial.emerging_hotspots` | operator | `geo-emerging.spq` |
| `geo_emerging_hotspots_rules` | `spatial.emerging_hotspots_rules` | operator | `geo-emerging.spq` |
| `GEO_F` | `spatial.WGS84_F` | constant | `geo.spq` |
| `geo_foreign` | `spatial.foreign` | function | `geo-types.spq` |
| `geo_frechet_done` | `spatial.frechet_done` | function | `geo-compare.spq` |
| `geo_frechet_end` | `spatial.frechet_end` | operator | `geo-compare.spq` |
| `geo_frechet_rounds` | `spatial.frechet_rounds` | operator | `geo-compare.spq` |
| `geo_frechet_start` | `spatial.frechet_start` | operator | `geo-compare.spq` |
| `geo_from_geoarrow` | `spatial.from_geoarrow` | function | `geoarrow.spq` |
| `geo_fromflatgeobuf` | `spatial.fromflatgeobuf` | operator | `geo-formats.spq` |
| `geo_gc_addresses` | `spatial.gc_addresses` | operator | `geo-geocode.spq` |
| `geo_gc_fsa` | `spatial.gc_fsa` | operator | `geo-geocode.spq` |
| `geo_gc_munis` | `spatial.gc_munis` | operator | `geo-geocode.spq` |
| `geo_gc_post` | `spatial.gc_post` | operator | `geo-geocode.spq` |
| `geo_gc_segments` | `spatial.gc_segments` | operator | `geo-geocode.spq` |
| `geo_gc_streets` | `spatial.gc_streets` | operator | `geo-geocode.spq` |
| `geo_gc_streets_rqrr` | `spatial.gc_streets_rqrr` | operator | `geo-geocode.spq` |
| `geo_gc_words` | `spatial.gc_words` | operator | `geo-geocode.spq` |
| `geo_geary` | `spatial.geary` | operator | `geo-autocorr.spq` |
| `geo_geoarrow_rows` | `spatial.geoarrow_rows` | operator | `geoarrow.spq` |
| `geo_geocode` | `spatial.geocode` | operator | `geo-geocode.spq` |
| `geo_geodesic` | `spatial.geodesic` | function | `geo.spq` |
| `geo_geometric_median` | `spatial.geometric_median` | function | `geo-points.spq` |
| `geo_gi` | `spatial.gi` | operator | `geo-stats.spq` |
| `geo_gi_star` | `spatial.gi_star` | operator | `geo-stats.spq` |
| `geo_gwr` | `spatial.gwr` | operator | `geo-gw.spq` |
| `geo_gwr_bw` | `spatial.gwr_bw` | operator | `geo-gw.spq` |
| `geo_gwss` | `spatial.gwss` | operator | `geo-gw.spq` |
| `geo_hex_bin` | `spatial.hex_bin` | operator | `geo-hex.spq` |
| `geo_hex_cell` | `spatial.hex_cell` | function | `geo-hex.spq` |
| `geo_hex_center` | `spatial.hex_center` | function | `geo-hex.spq` |
| `geo_hex_polygon` | `spatial.hex_polygon` | function | `geo-hex.spq` |
| `geo_idw` | `spatial.idw` | operator | `geo-interp.spq` |
| `geo_idw_cv` | `spatial.idw_cv` | operator | `geo-krige.spq` |
| `geo_idw_points` | `spatial.idw_points` | operator | `geo-interp.spq` |
| `geo_intersection_area` | `spatial.intersection_area` | operator | `geo-area.spq` |
| `GEO_IV_CS` | `spatial.IV_CS` | constant | `geo-valid.spq` |
| `geo_joincount` | `spatial.joincount` | operator | `geo-autocorr.spq` |
| `geo_kde` | `spatial.kde` | operator | `geo-points.spq` |
| `geo_kde_bandwidth` | `spatial.kde_bandwidth` | operator | `geo-points.spq` |
| `geo_kde_sum` | `spatial.kde_sum` | operator | `geo-points.spq` |
| `geo_kest` | `spatial.kest` | operator | `geo-pattern.spq` |
| `geo_kind` | `spatial.kindof` | function | `geo-types.spq` |
| `geo_kmeans_assign` | `spatial.kmeans_assign` | operator | `geo-cluster.spq` |
| `geo_kmeans_rounds` | `spatial.kmeans_rounds` | operator | `geo-cluster.spq` |
| `geo_kmeans_seeds` | `spatial.kmeans_seeds` | operator | `geo-cluster.spq` |
| `geo_kmeans_start` | `spatial.kmeans_start` | operator | `geo-cluster.spq` |
| `geo_knn` | `spatial.knn` | operator | `geo-knn.spq` |
| `geo_knn_others` | `spatial.knn_others` | operator | `geo-knn.spq` |
| `geo_krige_cv` | `spatial.krige_cv` | operator | `geo-krige.spq` |
| `geo_krige_points` | `spatial.krige_points` | operator | `geo-krige.spq` |
| `geo_lambert_scale` | `spatial.lambert_scale` | function | `geo-buffer.spq` |
| `geo_lee` | `spatial.lee` | operator | `geo-autocorr.spq` |
| `geo_length_in` | `spatial.length_in` | operator | `geo-area.spq` |
| `geo_lisa` | `spatial.lisa` | operator | `geo-stats.spq` |
| `geo_lisa_perm` | `spatial.lisa_perm` | operator | `geo-perm.spq` |
| `geo_locate` | `spatial.locate` | operator | `geo-rel.spq` |
| `geo_makevalid_segments` | `spatial.makevalid_segments` | operator | `geo-repair.spq` |
| `geo_maximum_inscribed_circle` | `spatial.maximum_inscribed_circle` | operator | `geo-hull.spq` |
| `geo_mean_center` | `spatial.mean_center` | operator | `geo-points.spq` |
| `geo_moran` | `spatial.moran` | operator | `geo-stats.spq` |
| `geo_moran_mc` | `spatial.moran_mc` | operator | `geo-perm.spq` |
| `geo_near_boxes` | `spatial.near_boxes` | operator | `geo.spq` |
| `geo_norm_cdf` | `spatial.norm_cdf` | function | `geo-stats.spq` |
| `geo_norm_p2` | `spatial.norm_p2` | function | `geo-stats.spq` |
| `geo_norm_sf` | `spatial.norm_sf` | function | `geo-stats.spq` |
| `geo_overlay_cells` | `spatial.overlay_cells` | operator | `geo-overlay.spq` |
| `geo_overlay_classify` | `spatial.overlay_classify` | operator | `geo-overlay.spq` |
| `geo_overlay_difference` | `spatial.overlay_difference` | operator | `geo-overlay.spq` |
| `geo_overlay_difference_by_fid` | `spatial.overlay_difference_by_fid` | operator | `geo-overlay.spq` |
| `geo_overlay_distinct` | `spatial.overlay_distinct` | operator | `geo-overlay.spq` |
| `geo_overlay_edges` | `spatial.overlay_edges` | operator | `geo-overlay.spq` |
| `geo_overlay_even_odd` | `spatial.overlay_even_odd` | operator | `geo-overlay.spq` |
| `geo_overlay_hot` | `spatial.overlay_hot` | operator | `geo-overlay.spq` |
| `geo_overlay_intersection` | `spatial.overlay_intersection` | operator | `geo-overlay.spq` |
| `geo_overlay_net` | `spatial.overlay_net` | operator | `geo-overlay.spq` |
| `geo_overlay_pieces` | `spatial.overlay_pieces` | operator | `geo-overlay.spq` |
| `geo_overlay_segments` | `spatial.overlay_segments` | operator | `geo-overlay.spq` |
| `geo_overlay_sides` | `spatial.overlay_sides` | operator | `geo-overlay.spq` |
| `geo_overlay_symdifference` | `spatial.overlay_symdifference` | operator | `geo-overlay.spq` |
| `geo_overlay_union` | `spatial.overlay_union` | operator | `geo-overlay.spq` |
| `GEO_OX` | `spatial.OX` | constant | `geo-rel.spq` |
| `GEO_OY` | `spatial.OY` | constant | `geo-rel.spq` |
| `geo_parts` | `spatial.parts` | function | `geo-types.spq` |
| `geo_point_cells` | `spatial.point_cells` | operator | `geo.spq` |
| `geo_point_distance` | `spatial.point_distance` | operator | `geo.spq` |
| `geo_point_on_surface` | `spatial.point_on_surface` | operator | `geo.spq` |
| `geo_polygons` | `spatial.polygons` | operator | `geo.spq` |
| `geo_prepare` | `spatial.prepare` | operator | `geo-rel.spq` |
| `geo_prepare_area` | `spatial.prepare_area` | operator | `geo-area.spq` |
| `geo_prepare_knn` | `spatial.prepare_knn` | operator | `geo-knn.spq` |
| `geo_prepare_lines` | `spatial.prepare_lines` | operator | `geo-area.spq` |
| `geo_prepare_locate` | `spatial.prepare_locate` | operator | `geo-rel.spq` |
| `geo_prepare_valid` | `spatial.prepare_valid` | operator | `geo-valid.spq` |
| `geo_quadrat_test` | `spatial.quadrat_test` | operator | `geo-pattern.spq` |
| `GEO_REC_CHUNK` | `spatial.REC_CHUNK` | constant | `geo-build-rec.spq` |
| `geo_relate` | `spatial.relate` | operator | `geo-rel.spq` |
| `geo_relrisk` | `spatial.relrisk` | operator | `geo-relrisk.spq` |
| `geo_relrisk_bw` | `spatial.relrisk_bw` | operator | `geo-relrisk.spq` |
| `GEO_SCALE` | `spatial.COORD_SCALE` | constant | `geo-rel.spq` |
| `geo_scan` | `spatial.scan` | operator | `geo-scan.spq` |
| `GEO_SEQ` | `spatial.SEQ` | named query | `geo-rel.spq` |
| `GEO_SIZES` | `spatial.SIZES` | constant | `geo-rel.spq` |
| `geo_spatial_lag` | `spatial.spatial_lag` | operator | `geo-stats.spq` |
| `geo_square_grid` | `spatial.square_grid` | operator | `geo-points.spq` |
| `geo_std_distance` | `spatial.std_distance` | operator | `geo-points.spq` |
| `geo_std_ellipse` | `spatial.std_ellipse` | operator | `geo-points.spq` |
| `geo_subdivide_boxes` | `spatial.subdivide_boxes` | operator | `geo-lines.spq` |
| `geo_subdivide_lines` | `spatial.subdivide_lines` | operator | `geo-lines.spq` |
| `geo_subdivide_mark` | `spatial.subdivide_mark` | operator | `geo-lines.spq` |
| `geo_to_multipolygon` | `spatial.to_multipolygon` | function | `geo.spq` |
| `geo_tps_points` | `spatial.tps_points` | operator | `geo-tps.spq` |
| `geo_typed` | `spatial.typed` | function | `geo-types.spq` |
| `geo_typed_as` | `spatial.typed_as` | function | `geo-types.spq` |
| `geo_typed_collection` | `spatial.typed_collection` | function | `geo-types.spq` |
| `geo_typed_feature` | `spatial.typed_feature` | function | `geo-types.spq` |
| `geo_untyped` | `spatial.untyped` | function | `geo-types.spq` |
| `geo_untyped_collection` | `spatial.untyped_collection` | function | `geo-types.spq` |
| `geo_untyped_feature` | `spatial.untyped_feature` | function | `geo-types.spq` |
| `geo_valid_pairs` | `spatial.valid_pairs` | operator | `geo-valid.spq` |
| `geo_validate` | `spatial.validate` | operator | `geo-valid.spq` |
| `geo_variogram` | `spatial.variogram` | operator | `geo-interp.spq` |
| `geo_variogram_fit` | `spatial.variogram_fit` | operator | `geo-interp.spq` |
| `geo_voronoi` | `spatial.voronoi` | operator | `geo-voronoi.spq` |
| `geo_weights_contig` | `spatial.weights_contig` | operator | `geo-stats.spq` |
| `geo_weights_dist` | `spatial.weights_dist` | operator | `geo-stats.spq` |
| `geo_weights_knn` | `spatial.weights_knn` | operator | `geo-stats.spq` |
| `geo_weights_row` | `spatial.weights_row` | operator | `geo-stats.spq` |
| `geo_weights_self` | `spatial.weights_self` | operator | `geo-stats.spq` |
| `Geometry` | `spatial.Geometry` | type | `geo-types.spq` |
| `GeometryCollection` | `spatial.GeometryCollection` | type | `geo-types.spq` |
| `LineString` | `spatial.LineString` | type | `geo-types.spq` |
| `MultiLineString` | `spatial.MultiLineString` | type | `geo-types.spq` |
| `MultiPoint` | `spatial.MultiPoint` | type | `geo-types.spq` |
| `MultiPolygon` | `spatial.MultiPolygon` | type | `geo-types.spq` |
| `Point` | `spatial.Point` | type | `geo-types.spq` |
| `Polygon` | `spatial.Polygon` | type | `geo-types.spq` |
| `Position` | `spatial.Position` | type | `geo-types.spq` |
| `st_addbbox` | `spatial.addbbox` | function | `st.spq` |
| `st_affine` | `spatial.affine` | function | `st-extra.spq` |
| `st_area` | `spatial.area` | function | `st.spq` |
| `st_asbinary` | `spatial.asbinary` | function | `geo-formats.spq` |
| `st_asencodedpolyline` | `spatial.asencodedpolyline` | function | `geo-formats.spq` |
| `st_asencodedpolyline_p` | `spatial.asencodedpolyline_p` | function | `geo-formats.spq` |
| `st_asewkb` | `spatial.asewkb` | function | `geo-formats.spq` |
| `st_asewkt` | `spatial.asewkt` | function | `st-extra.spq` |
| `st_asgeojson` | `spatial.asgeojson` | function | `st.spq` |
| `st_asgeojson_digits` | `spatial.asgeojson_digits` | function | `st.spq` |
| `st_asgml` | `spatial.asgml` | function | `st-extra.spq` |
| `st_asgml_digits` | `spatial.asgml_digits` | function | `st-extra.spq` |
| `st_ashexewkb` | `spatial.ashexewkb` | function | `geo-formats.spq` |
| `st_askml` | `spatial.askml` | function | `st-extra.spq` |
| `st_askml_digits` | `spatial.askml_digits` | function | `st-extra.spq` |
| `st_asmvtgeom` | `spatial.asmvtgeom` | function | `geo-formats.spq` |
| `st_assvg` | `spatial.assvg` | function | `st-extra.spq` |
| `st_assvg_opts` | `spatial.assvg_opts` | function | `st-extra.spq` |
| `st_astext` | `spatial.astext` | function | `st.spq` |
| `st_azimuth` | `spatial.azimuth` | function | `st.spq` |
| `st_centroid` | `spatial.centroid` | function | `st.spq` |
| `st_clipbybox2d` | `spatial.clipbybox2d` | function | `st-extra.spq` |
| `st_closestpoint` | `spatial.closestpoint` | function | `st-extra.spq` |
| `st_collect` | `spatial.collect_geom` | function | `st-extra.spq` |
| `st_collect_array` | `spatial.collect_geom_array` | function | `st-extra.spq` |
| `st_contains` | `spatial.contains` | function | `st.spq` |
| `st_containsproperly` | `spatial.containsproperly` | function | `st.spq` |
| `st_convexhull` | `spatial.convexhull` | function | `geo-hull.spq` |
| `st_coveredby` | `spatial.coveredby` | function | `st.spq` |
| `st_covers` | `spatial.covers` | function | `st.spq` |
| `st_dimension` | `spatial.dimension` | function | `st.spq` |
| `st_disjoint` | `spatial.disjoint` | function | `st.spq` |
| `st_distance` | `spatial.distance` | function | `st.spq` |
| `st_distancesphere` | `spatial.distancesphere` | function | `st-extra.spq` |
| `st_distancespheroid` | `spatial.distancespheroid` | function | `st.spq` |
| `st_dropbbox` | `spatial.dropbbox` | function | `st.spq` |
| `st_dwithin` | `spatial.dwithin` | function | `st.spq` |
| `st_endpoint` | `spatial.endpoint` | function | `st.spq` |
| `st_envelope` | `spatial.envelope` | function | `st.spq` |
| `st_expand` | `spatial.expand` | function | `st.spq` |
| `st_extent` | `spatial.extent` | function | `st-extra.spq` |
| `st_exteriorring` | `spatial.exteriorring` | function | `st.spq` |
| `st_flipcoordinates` | `spatial.flipcoordinates` | function | `st.spq` |
| `st_force2d` | `spatial.force2d` | function | `st.spq` |
| `st_generatepoints` | `spatial.generatepoints` | function | `geo-points.spq` |
| `st_geohash` | `spatial.geohash` | function | `st-extra.spq` |
| `st_geohash_n` | `spatial.geohash_n` | function | `st-extra.spq` |
| `st_geometricmedian` | `spatial.geometricmedian` | function | `geo-points.spq` |
| `st_geometryn` | `spatial.geometryn` | function | `st.spq` |
| `st_geometrytype` | `spatial.geometrytype` | function | `st.spq` |
| `st_geomfromewkb` | `spatial.geomfromewkb` | function | `geo-formats.spq` |
| `st_geomfromewkt` | `spatial.geomfromewkt` | function | `st-extra.spq` |
| `st_geomfromgeojson` | `spatial.geomfromgeojson` | function | `st.spq` |
| `st_geomfromtext` | `spatial.geomfromtext` | function | `st-extra.spq` |
| `st_geomfromwkb` | `spatial.geomfromwkb` | function | `geo-formats.spq` |
| `st_hasbbox` | `spatial.hasbbox` | function | `st.spq` |
| `st_hausdorffdistance` | `spatial.hausdorffdistance` | function | `geo-compare.spq` |
| `st_interiorringn` | `spatial.interiorringn` | function | `st.spq` |
| `st_intersects` | `spatial.intersects` | function | `st.spq` |
| `st_isclosed` | `spatial.isclosed` | function | `st.spq` |
| `st_isempty` | `spatial.isempty` | function | `st.spq` |
| `st_length` | `spatial.length` | function | `st.spq` |
| `st_linefromencodedpolyline` | `spatial.linefromencodedpolyline` | function | `geo-formats.spq` |
| `st_linefromencodedpolyline_p` | `spatial.linefromencodedpolyline_p` | function | `geo-formats.spq` |
| `st_lineinterpolatepoint` | `spatial.lineinterpolatepoint` | function | `st-extra.spq` |
| `st_linelocatepoint` | `spatial.linelocatepoint` | function | `geo-lines.spq` |
| `st_linemerge` | `spatial.linemerge` | function | `geo-lines.spq` |
| `st_linesubstring` | `spatial.linesubstring` | function | `st-extra.spq` |
| `st_longestline` | `spatial.longestline` | function | `geo-compare.spq` |
| `st_makeenvelope` | `spatial.makeenvelope` | function | `st.spq` |
| `st_makeline` | `spatial.makeline` | function | `st.spq` |
| `st_makepoint` | `spatial.makepoint` | function | `st.spq` |
| `st_makepolygon` | `spatial.makepolygon` | function | `st.spq` |
| `st_maxdistance` | `spatial.maxdistance` | function | `geo-compare.spq` |
| `st_minimumboundingcircle` | `spatial.minimumboundingcircle` | function | `geo-hull.spq` |
| `st_minimumboundingradius` | `spatial.minimumboundingradius` | function | `geo-hull.spq` |
| `st_multi` | `spatial.multi` | function | `st.spq` |
| `st_node` | `spatial.node` | function | `geo-lines.spq` |
| `st_npoints` | `spatial.npoints` | function | `st.spq` |
| `st_numgeometries` | `spatial.numgeometries` | function | `st.spq` |
| `st_numinteriorrings` | `spatial.numinteriorrings` | function | `st.spq` |
| `st_numpoints` | `spatial.numpoints` | function | `st-extra.spq` |
| `st_orientedenvelope` | `spatial.orientedenvelope` | function | `geo-hull.spq` |
| `st_perimeter` | `spatial.perimeter` | function | `st.spq` |
| `st_point` | `spatial.point` | function | `st.spq` |
| `st_pointfromgeohash` | `spatial.pointfromgeohash` | function | `st-extra.spq` |
| `st_pointfromgeohash_n` | `spatial.pointfromgeohash_n` | function | `st-extra.spq` |
| `st_pointn` | `spatial.pointn` | function | `st.spq` |
| `st_polygon` | `spatial.polygon` | function | `st-extra.spq` |
| `st_project` | `spatial.project` | function | `st.spq` |
| `st_relatematch` | `spatial.relatematch` | function | `st.spq` |
| `st_reverse` | `spatial.reverse_geom` | function | `st.spq` |
| `st_rotate` | `spatial.rotate` | function | `st-extra.spq` |
| `st_rotate_origin` | `spatial.rotate_origin` | function | `st-extra.spq` |
| `st_scale` | `spatial.scale` | function | `st-extra.spq` |
| `st_segmentize` | `spatial.segmentize` | function | `geo-lines.spq` |
| `st_setsrid` | `spatial.setsrid` | function | `st.spq` |
| `st_shortestline` | `spatial.shortestline` | function | `st-extra.spq` |
| `st_snaptogrid` | `spatial.snaptogrid` | function | `st-extra.spq` |
| `st_snaptogrid_origin` | `spatial.snaptogrid_origin` | function | `st-extra.spq` |
| `st_snaptogrid_xy` | `spatial.snaptogrid_xy` | function | `st-extra.spq` |
| `st_split` | `spatial.split_geom` | function | `geo-lines.spq` |
| `st_srid` | `spatial.srid` | function | `st.spq` |
| `st_startpoint` | `spatial.startpoint` | function | `st.spq` |
| `st_tileenvelope` | `spatial.tileenvelope` | function | `geo-formats.spq` |
| `st_transform` | `spatial.transform` | function | `st-extra.spq` |
| `st_translate` | `spatial.translate` | function | `st-extra.spq` |
| `st_within` | `spatial.within` | function | `st.spq` |
| `st_x` | `spatial.x` | function | `st.spq` |
| `st_xmax` | `spatial.xmax` | function | `st.spq` |
| `st_xmin` | `spatial.xmin` | function | `st.spq` |
| `st_y` | `spatial.y` | function | `st.spq` |
| `st_ymax` | `spatial.ymax` | function | `st.spq` |
| `st_ymin` | `spatial.ymin` | function | `st.spq` |
