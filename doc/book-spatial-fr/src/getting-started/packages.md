# Les deux packages {#the-two-packages}

>[!WARNING]
> **Prototype 3.0**, pour SuperDB avec les packages ([superdb/super#7807](https://github.com/superdb/super/pull/7807),
> pas encore fusionnée). Voir [Installation](install.md).

En 3.0, l'extension forme deux packages SuperSQL :

| Package | Dossier | Import | Membres |
|---|---|---|---|
| `spatial` | la racine du dépôt (`package.sup`, scripts dans `lib/`) | `import spatial` | toute la bibliothèque, un seul nom par chose : 154 fonctions, 150 opérateurs, 15 constantes, 1 requête nommée, 10 types |
| `postgis` | `postgis/` | `import postgis` (avec `import spatial` pour nommer les types) | les 114 noms PostGIS de la 2.x (`st_area`, `st_contains`, …), chacun appelant sa fonction de `spatial` |

## Le package `spatial` {#the-spatial-package}

Chaque membre porte le préfixe du package, sans les préfixes de la 2.x (`st_`, `geo_`, `GEO_`) :

| 2.x | 3.0 |
|---|---|
| `st_area(g)` | `spatial.area(g)` |
| `st_astext(g)` | `spatial.astext(g)` |
| `geo_knn 'layer', 3` | `spatial.knn 'layer', 3` |
| `geo_typed(g)` | `spatial.typed(g)` |
| `GEO_SEQ` | `spatial.SEQ` |
| `<Point>` | `<spatial.Point>` |

Quelques noms font exception, parce que le nom court était déjà pris ou poserait problème :

| 2.x | 3.0 | Pourquoi |
|---|---|---|
| `geo_area` (opérateur) | `spatial.areas` | `area` est la fonction : fonctions et opérateurs partagent un seul espace de noms |
| `st_split` | `spatial.split_geom` | `split` masquerait la fonction intégrée de SuperDB, qu'appelle la bibliothèque |
| `st_collect`, `st_collect_array` | `spatial.collect_geom`, `spatial.collect_geom_array` | `collect` masquerait l'agrégat intégré de SuperDB |
| `st_reverse` | `spatial.reverse_geom` | `reverse` masquerait la fonction intégrée de SuperDB |
| `geo_kind` | `spatial.kindof` | `kind` masquerait la fonction intégrée de SuperDB |
| `geo9_intersects` … `geo9_containsproperly` (10) | `spatial.im_intersects` … `spatial.im_containsproperly` | prédicats sur une matrice DE-9IM ; le nom court désigne le prédicat sur des géométries (`spatial.intersects`) |
| `geo9_contacts`, `geo9_points`, `geo9_locate_points`, `geo9_nlocate_points` | `spatial.de9im_contacts`, `spatial.de9im_points`, `spatial.de9im_locate_points`, `spatial.de9im_nlocate_points` | la famille DE-9IM ; `spatial.contacts` est l'opérateur de `spatial.relate` |
| `GEO_A`, `GEO_B`, `GEO_F` | `spatial.WGS84_A`, `spatial.WGS84_B`, `spatial.WGS84_F` | dans le package, une constante masque le champ du même nom, et `A` et `B` sont des noms de champs courants |
| `GEO_SCALE` | `spatial.COORD_SCALE` | il ne se distinguerait de `spatial.scale` que par la casse |

Les tables de la base que remplissent les opérateurs (`geo_boxes`, `geo_bands`, `geo_cells`, …) gardent leur nom, sauf
deux qui portaient celui de leur opérateur : `geo_contacts` devient `contacts` et `geo9_contacts` devient
`de9im_contacts`. Les noms privés de la bibliothèque (`_…`) ne changent pas ; ils restent accessibles par
`spatial._…`, mais ne font pas partie de l'interface.

### Des types nommés par le package {#types-are-named-by-the-package}

Un type déclaré dans un package porte, dans les résultats, le nom du package : un point typé est désormais un
`spatial.Point`, et `typeof` donne `<"spatial.Point">` :

```mdtest-command
super -s -c "import spatial values spatial.typed({type:'Point',coordinates:[-71.2,46.8]})"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.2,46.8]}::spatial.Point
```

GeoJSON, WKT et WKB continuent de nommer le type de géométrie sans préfixe (`"Point"`). Deux conséquences :
- Les couches typées stockées par la 2.x (un type `Point` sans préfixe) ne sont pas des `spatial.Point` : convertissez-les
  en GeoJSON avec la 2.x (`geo_untyped`), ou chargez-les de nouveau, avant de les lire avec la 3.0.
- `super get -as` installe un package sous un autre nom, et ses types prennent alors ce nom : installez `spatial` sous
  son propre nom si vos données stockées nomment leurs types.

## Le package `postgis` {#the-postgis-package}

Pour garder les habitudes de PostGIS, et pour migrer pas à pas des requêtes écrites pour la 2.x, `postgis` conserve
les noms `st_*`. Chacun est une fonction d'une ligne qui appelle `spatial` :

```
fn st_area(a0): ( spatial.area(a0) )
```

Son coût est nul sur le moteur Rust. Un package ne réexporte pas les types d'un autre : une requête qui emploie
`postgis` et nomme un type importe donc aussi `spatial` (ou écrit `<spatial.Point>`, qui fonctionne sans import) :

```mdtest-command
super -s -c "import postgis import spatial values postgis.st_astext(postgis.st_point(-71.2, 46.8)), typeof(postgis.st_point(0, 0)) == <spatial.Point>"
```
```mdtest-output
"POINT(-71.2 46.8)"
true
```

Les opérateurs (`geo_*`) et les autres noms de la 2.x n'ont pas de jumeau dans `postgis` : employez leur nom dans
`spatial`.

## Des noms de la 2.x aux noms de la 3.0 {#from-2x-names-to-30-names}

Chaque nom public de la 2.x et son nom en 3.0, avec son genre et le fichier qui le définit :

| 2.x | 3.0 | Genre | Fichier |
|---|---|---|---|
| `BBox` | `spatial.BBox` | type | `geo-types.spq` |
| `geo9_contacts` | `spatial.de9im_contacts` | opérateur | `geo-de9im.spq` |
| `geo9_contains` | `spatial.im_contains` | fonction | `geo-de9im.spq` |
| `geo9_containsproperly` | `spatial.im_containsproperly` | fonction | `geo-de9im.spq` |
| `geo9_coveredby` | `spatial.im_coveredby` | fonction | `geo-de9im.spq` |
| `geo9_covers` | `spatial.im_covers` | fonction | `geo-de9im.spq` |
| `geo9_disjoint` | `spatial.im_disjoint` | fonction | `geo-de9im.spq` |
| `geo9_equals` | `spatial.im_equals` | fonction | `geo-de9im.spq` |
| `geo9_intersects` | `spatial.im_intersects` | fonction | `geo-de9im.spq` |
| `geo9_locate_points` | `spatial.de9im_locate_points` | opérateur | `geo-de9im.spq` |
| `geo9_nlocate_points` | `spatial.de9im_nlocate_points` | opérateur | `geo-de9im.spq` |
| `geo9_overlaps` | `spatial.im_overlaps` | fonction | `geo-de9im.spq` |
| `geo9_points` | `spatial.de9im_points` | opérateur | `geo-de9im.spq` |
| `geo9_touches` | `spatial.im_touches` | fonction | `geo-de9im.spq` |
| `geo9_within` | `spatial.im_within` | fonction | `geo-de9im.spq` |
| `GEO_A` | `spatial.WGS84_A` | constante | `geo.spq` |
| `geo_address_key` | `spatial.address_key` | fonction | `geo-geocode.spq` |
| `geo_address_parse` | `spatial.address_parse` | fonction | `geo-geocode.spq` |
| `geo_area` | `spatial.areas` | opérateur | `geo.spq` |
| `GEO_AREA_BLOCK` | `spatial.AREA_BLOCK` | constante | `geo-area.spq` |
| `geo_area_shares` | `spatial.area_shares` | opérateur | `geo-area.spq` |
| `GEO_AREA_SLACK` | `spatial.AREA_SLACK` | constante | `geo-area.spq` |
| `GEO_AREA_SLACK_M2` | `spatial.AREA_SLACK_M2` | constante | `geo-area.spq` |
| `geo_asflatgeobuf` | `spatial.asflatgeobuf` | opérateur | `geo-formats.spq` |
| `geo_asmvt` | `spatial.asmvt` | opérateur | `geo-formats.spq` |
| `GEO_B` | `spatial.WGS84_B` | constante | `geo.spq` |
| `geo_bbox` | `spatial.bbox` | fonction | `geo.spq` |
| `geo_box_cells` | `spatial.box_cells` | opérateur | `geo.spq` |
| `geo_buffer_capsules` | `spatial.buffer_capsules` | opérateur | `geo-buffer.spq` |
| `geo_buffer_pieces` | `spatial.buffer_pieces` | opérateur | `geo-buffer.spq` |
| `geo_buffer_segments` | `spatial.buffer_segments` | opérateur | `geo-buffer.spq` |
| `geo_build_cancel` | `spatial.build_cancel` | opérateur | `geo-build.spq` |
| `geo_build_cut` | `spatial.build_cut` | opérateur | `geo-build.spq` |
| `geo_build_degenerate` | `spatial.build_degenerate` | opérateur | `geo-build-rec.spq` |
| `geo_build_lab_round` | `spatial.build_lab_round` | opérateur | `geo-build.spq` |
| `geo_build_polygons` | `spatial.build_polygons` | opérateur | `geo-build.spq` |
| `geo_build_rank_round` | `spatial.build_rank_round` | opérateur | `geo-build.spq` |
| `geo_build_rings` | `spatial.build_rings` | opérateur | `geo-build.spq` |
| `geo_build_rings_rec` | `spatial.build_rings_rec` | opérateur | `geo-build-rec.spq` |
| `geo_build_segments` | `spatial.build_segments` | opérateur | `geo-build.spq` |
| `geo_build_split` | `spatial.build_split` | opérateur | `geo-build.spq` |
| `geo_build_succ` | `spatial.build_succ` | opérateur | `geo-build.spq` |
| `geo_chisq_cdf` | `spatial.chisq_cdf` | fonction | `geo-stats.spq` |
| `geo_chisq_sf` | `spatial.chisq_sf` | fonction | `geo-stats.spq` |
| `geo_clark_evans` | `spatial.clark_evans` | opérateur | `geo-points.spq` |
| `geo_cluster_intersecting` | `spatial.cluster_intersecting` | opérateur | `geo-cluster.spq` |
| `geo_cluster_within` | `spatial.cluster_within` | opérateur | `geo-knn.spq` |
| `geo_components` | `spatial.components` | opérateur | `geo-cluster.spq` |
| `geo_concave_fill` | `spatial.concave_fill` | opérateur | `geo-concave.spq` |
| `geo_concave_rounds` | `spatial.concave_rounds` | opérateur | `geo-concave.spq` |
| `geo_concave_segments` | `spatial.concave_segments` | opérateur | `geo-concave.spq` |
| `geo_concave_start` | `spatial.concave_start` | opérateur | `geo-concave.spq` |
| `geo_contacts` | `spatial.contacts` | opérateur | `geo-rel.spq` |
| `geo_coords` | `spatial.coords` | fonction | `geo-types.spq` |
| `geo_crossings` | `spatial.crossings` | opérateur | `geo-area.spq` |
| `GEO_CS` | `spatial.CS` | constante | `geo-rel.spq` |
| `geo_dbscan` | `spatial.dbscan` | opérateur | `geo-knn.spq` |
| `geo_de9im` | `spatial.de9im` | opérateur | `geo-de9im.spq` |
| `geo_de9im_staged` | `spatial.de9im_staged` | opérateur | `geo-de9im.spq` |
| `geo_delaunay` | `spatial.delaunay` | opérateur | `geo-voronoi.spq` |
| `GEO_DP_BIG` | `spatial.DP_BIG` | constante | `geo-simplify.spq` |
| `GEO_DP_CELL` | `spatial.DP_CELL` | constante | `geo-simplify.spq` |
| `geo_dp_cells` | `spatial.dp_cells` | opérateur | `geo-simplify.spq` |
| `geo_dp_chains` | `spatial.dp_chains` | opérateur | `geo-simplify.spq` |
| `geo_dp_conflicts` | `spatial.dp_conflicts` | opérateur | `geo-simplify.spq` |
| `geo_dp_degrees` | `spatial.dp_degrees` | opérateur | `geo-simplify.spq` |
| `geo_dp_kept_points` | `spatial.dp_kept_points` | opérateur | `geo-simplify.spq` |
| `geo_dp_loops` | `spatial.dp_loops` | opérateur | `geo-simplify.spq` |
| `geo_dp_rebuild` | `spatial.dp_rebuild` | opérateur | `geo-simplify.spq` |
| `geo_dp_round` | `spatial.dp_round` | opérateur | `geo-simplify.spq` |
| `geo_dp_segments` | `spatial.dp_segments` | opérateur | `geo-simplify.spq` |
| `geo_dp_start` | `spatial.dp_start` | opérateur | `geo-simplify.spq` |
| `geo_dp_swallow` | `spatial.dp_swallow` | opérateur | `geo-simplify.spq` |
| `geo_dp_vertices` | `spatial.dp_vertices` | opérateur | `geo-simplify.spq` |
| `geo_eb_rate` | `spatial.eb_rate` | opérateur | `geo-stats.spq` |
| `geo_edge_area` | `spatial.edge_area` | fonction | `geo.spq` |
| `geo_edge_area_short` | `spatial.edge_area_short` | fonction | `geo.spq` |
| `geo_edge_rows` | `spatial.edge_rows` | opérateur | `geo.spq` |
| `geo_emerging_hotspots` | `spatial.emerging_hotspots` | opérateur | `geo-emerging.spq` |
| `geo_emerging_hotspots_rules` | `spatial.emerging_hotspots_rules` | opérateur | `geo-emerging.spq` |
| `GEO_F` | `spatial.WGS84_F` | constante | `geo.spq` |
| `geo_foreign` | `spatial.foreign` | fonction | `geo-types.spq` |
| `geo_frechet_done` | `spatial.frechet_done` | fonction | `geo-compare.spq` |
| `geo_frechet_end` | `spatial.frechet_end` | opérateur | `geo-compare.spq` |
| `geo_frechet_rounds` | `spatial.frechet_rounds` | opérateur | `geo-compare.spq` |
| `geo_frechet_start` | `spatial.frechet_start` | opérateur | `geo-compare.spq` |
| `geo_from_geoarrow` | `spatial.from_geoarrow` | fonction | `geoarrow.spq` |
| `geo_fromflatgeobuf` | `spatial.fromflatgeobuf` | opérateur | `geo-formats.spq` |
| `geo_gc_addresses` | `spatial.gc_addresses` | opérateur | `geo-geocode.spq` |
| `geo_gc_fsa` | `spatial.gc_fsa` | opérateur | `geo-geocode.spq` |
| `geo_gc_munis` | `spatial.gc_munis` | opérateur | `geo-geocode.spq` |
| `geo_gc_post` | `spatial.gc_post` | opérateur | `geo-geocode.spq` |
| `geo_gc_segments` | `spatial.gc_segments` | opérateur | `geo-geocode.spq` |
| `geo_gc_streets` | `spatial.gc_streets` | opérateur | `geo-geocode.spq` |
| `geo_gc_streets_rqrr` | `spatial.gc_streets_rqrr` | opérateur | `geo-geocode.spq` |
| `geo_gc_words` | `spatial.gc_words` | opérateur | `geo-geocode.spq` |
| `geo_geary` | `spatial.geary` | opérateur | `geo-autocorr.spq` |
| `geo_geoarrow_rows` | `spatial.geoarrow_rows` | opérateur | `geoarrow.spq` |
| `geo_geocode` | `spatial.geocode` | opérateur | `geo-geocode.spq` |
| `geo_geodesic` | `spatial.geodesic` | fonction | `geo.spq` |
| `geo_geometric_median` | `spatial.geometric_median` | fonction | `geo-points.spq` |
| `geo_gi` | `spatial.gi` | opérateur | `geo-stats.spq` |
| `geo_gi_star` | `spatial.gi_star` | opérateur | `geo-stats.spq` |
| `geo_gwr` | `spatial.gwr` | opérateur | `geo-gw.spq` |
| `geo_gwr_bw` | `spatial.gwr_bw` | opérateur | `geo-gw.spq` |
| `geo_gwss` | `spatial.gwss` | opérateur | `geo-gw.spq` |
| `geo_hex_bin` | `spatial.hex_bin` | opérateur | `geo-hex.spq` |
| `geo_hex_cell` | `spatial.hex_cell` | fonction | `geo-hex.spq` |
| `geo_hex_center` | `spatial.hex_center` | fonction | `geo-hex.spq` |
| `geo_hex_polygon` | `spatial.hex_polygon` | fonction | `geo-hex.spq` |
| `geo_idw` | `spatial.idw` | opérateur | `geo-interp.spq` |
| `geo_idw_cv` | `spatial.idw_cv` | opérateur | `geo-krige.spq` |
| `geo_idw_points` | `spatial.idw_points` | opérateur | `geo-interp.spq` |
| `geo_intersection_area` | `spatial.intersection_area` | opérateur | `geo-area.spq` |
| `GEO_IV_CS` | `spatial.IV_CS` | constante | `geo-valid.spq` |
| `geo_joincount` | `spatial.joincount` | opérateur | `geo-autocorr.spq` |
| `geo_kde` | `spatial.kde` | opérateur | `geo-points.spq` |
| `geo_kde_bandwidth` | `spatial.kde_bandwidth` | opérateur | `geo-points.spq` |
| `geo_kde_sum` | `spatial.kde_sum` | opérateur | `geo-points.spq` |
| `geo_kest` | `spatial.kest` | opérateur | `geo-pattern.spq` |
| `geo_kind` | `spatial.kindof` | fonction | `geo-types.spq` |
| `geo_kmeans_assign` | `spatial.kmeans_assign` | opérateur | `geo-cluster.spq` |
| `geo_kmeans_rounds` | `spatial.kmeans_rounds` | opérateur | `geo-cluster.spq` |
| `geo_kmeans_seeds` | `spatial.kmeans_seeds` | opérateur | `geo-cluster.spq` |
| `geo_kmeans_start` | `spatial.kmeans_start` | opérateur | `geo-cluster.spq` |
| `geo_knn` | `spatial.knn` | opérateur | `geo-knn.spq` |
| `geo_knn_others` | `spatial.knn_others` | opérateur | `geo-knn.spq` |
| `geo_krige_cv` | `spatial.krige_cv` | opérateur | `geo-krige.spq` |
| `geo_krige_points` | `spatial.krige_points` | opérateur | `geo-krige.spq` |
| `geo_lambert_scale` | `spatial.lambert_scale` | fonction | `geo-buffer.spq` |
| `geo_lee` | `spatial.lee` | opérateur | `geo-autocorr.spq` |
| `geo_length_in` | `spatial.length_in` | opérateur | `geo-area.spq` |
| `geo_lisa` | `spatial.lisa` | opérateur | `geo-stats.spq` |
| `geo_lisa_perm` | `spatial.lisa_perm` | opérateur | `geo-perm.spq` |
| `geo_locate` | `spatial.locate` | opérateur | `geo-rel.spq` |
| `geo_makevalid_segments` | `spatial.makevalid_segments` | opérateur | `geo-repair.spq` |
| `geo_maximum_inscribed_circle` | `spatial.maximum_inscribed_circle` | opérateur | `geo-hull.spq` |
| `geo_mean_center` | `spatial.mean_center` | opérateur | `geo-points.spq` |
| `geo_moran` | `spatial.moran` | opérateur | `geo-stats.spq` |
| `geo_moran_mc` | `spatial.moran_mc` | opérateur | `geo-perm.spq` |
| `geo_near_boxes` | `spatial.near_boxes` | opérateur | `geo.spq` |
| `geo_norm_cdf` | `spatial.norm_cdf` | fonction | `geo-stats.spq` |
| `geo_norm_p2` | `spatial.norm_p2` | fonction | `geo-stats.spq` |
| `geo_norm_sf` | `spatial.norm_sf` | fonction | `geo-stats.spq` |
| `geo_overlay_cells` | `spatial.overlay_cells` | opérateur | `geo-overlay.spq` |
| `geo_overlay_classify` | `spatial.overlay_classify` | opérateur | `geo-overlay.spq` |
| `geo_overlay_difference` | `spatial.overlay_difference` | opérateur | `geo-overlay.spq` |
| `geo_overlay_difference_by_fid` | `spatial.overlay_difference_by_fid` | opérateur | `geo-overlay.spq` |
| `geo_overlay_distinct` | `spatial.overlay_distinct` | opérateur | `geo-overlay.spq` |
| `geo_overlay_edges` | `spatial.overlay_edges` | opérateur | `geo-overlay.spq` |
| `geo_overlay_even_odd` | `spatial.overlay_even_odd` | opérateur | `geo-overlay.spq` |
| `geo_overlay_hot` | `spatial.overlay_hot` | opérateur | `geo-overlay.spq` |
| `geo_overlay_intersection` | `spatial.overlay_intersection` | opérateur | `geo-overlay.spq` |
| `geo_overlay_net` | `spatial.overlay_net` | opérateur | `geo-overlay.spq` |
| `geo_overlay_pieces` | `spatial.overlay_pieces` | opérateur | `geo-overlay.spq` |
| `geo_overlay_segments` | `spatial.overlay_segments` | opérateur | `geo-overlay.spq` |
| `geo_overlay_sides` | `spatial.overlay_sides` | opérateur | `geo-overlay.spq` |
| `geo_overlay_symdifference` | `spatial.overlay_symdifference` | opérateur | `geo-overlay.spq` |
| `geo_overlay_union` | `spatial.overlay_union` | opérateur | `geo-overlay.spq` |
| `GEO_OX` | `spatial.OX` | constante | `geo-rel.spq` |
| `GEO_OY` | `spatial.OY` | constante | `geo-rel.spq` |
| `geo_parts` | `spatial.parts` | fonction | `geo-types.spq` |
| `geo_point_cells` | `spatial.point_cells` | opérateur | `geo.spq` |
| `geo_point_distance` | `spatial.point_distance` | opérateur | `geo.spq` |
| `geo_point_on_surface` | `spatial.point_on_surface` | opérateur | `geo.spq` |
| `geo_polygons` | `spatial.polygons` | opérateur | `geo.spq` |
| `geo_prepare` | `spatial.prepare` | opérateur | `geo-rel.spq` |
| `geo_prepare_area` | `spatial.prepare_area` | opérateur | `geo-area.spq` |
| `geo_prepare_knn` | `spatial.prepare_knn` | opérateur | `geo-knn.spq` |
| `geo_prepare_lines` | `spatial.prepare_lines` | opérateur | `geo-area.spq` |
| `geo_prepare_locate` | `spatial.prepare_locate` | opérateur | `geo-rel.spq` |
| `geo_prepare_valid` | `spatial.prepare_valid` | opérateur | `geo-valid.spq` |
| `geo_quadrat_test` | `spatial.quadrat_test` | opérateur | `geo-pattern.spq` |
| `GEO_REC_CHUNK` | `spatial.REC_CHUNK` | constante | `geo-build-rec.spq` |
| `geo_relate` | `spatial.relate` | opérateur | `geo-rel.spq` |
| `geo_relrisk` | `spatial.relrisk` | opérateur | `geo-relrisk.spq` |
| `geo_relrisk_bw` | `spatial.relrisk_bw` | opérateur | `geo-relrisk.spq` |
| `GEO_SCALE` | `spatial.COORD_SCALE` | constante | `geo-rel.spq` |
| `geo_scan` | `spatial.scan` | opérateur | `geo-scan.spq` |
| `GEO_SEQ` | `spatial.SEQ` | requête nommée | `geo-rel.spq` |
| `GEO_SIZES` | `spatial.SIZES` | constante | `geo-rel.spq` |
| `geo_spatial_lag` | `spatial.spatial_lag` | opérateur | `geo-stats.spq` |
| `geo_square_grid` | `spatial.square_grid` | opérateur | `geo-points.spq` |
| `geo_std_distance` | `spatial.std_distance` | opérateur | `geo-points.spq` |
| `geo_std_ellipse` | `spatial.std_ellipse` | opérateur | `geo-points.spq` |
| `geo_subdivide_boxes` | `spatial.subdivide_boxes` | opérateur | `geo-lines.spq` |
| `geo_subdivide_lines` | `spatial.subdivide_lines` | opérateur | `geo-lines.spq` |
| `geo_subdivide_mark` | `spatial.subdivide_mark` | opérateur | `geo-lines.spq` |
| `geo_to_multipolygon` | `spatial.to_multipolygon` | fonction | `geo.spq` |
| `geo_tps_points` | `spatial.tps_points` | opérateur | `geo-tps.spq` |
| `geo_typed` | `spatial.typed` | fonction | `geo-types.spq` |
| `geo_typed_as` | `spatial.typed_as` | fonction | `geo-types.spq` |
| `geo_typed_collection` | `spatial.typed_collection` | fonction | `geo-types.spq` |
| `geo_typed_feature` | `spatial.typed_feature` | fonction | `geo-types.spq` |
| `geo_untyped` | `spatial.untyped` | fonction | `geo-types.spq` |
| `geo_untyped_collection` | `spatial.untyped_collection` | fonction | `geo-types.spq` |
| `geo_untyped_feature` | `spatial.untyped_feature` | fonction | `geo-types.spq` |
| `geo_valid_pairs` | `spatial.valid_pairs` | opérateur | `geo-valid.spq` |
| `geo_validate` | `spatial.validate` | opérateur | `geo-valid.spq` |
| `geo_variogram` | `spatial.variogram` | opérateur | `geo-interp.spq` |
| `geo_variogram_fit` | `spatial.variogram_fit` | opérateur | `geo-interp.spq` |
| `geo_voronoi` | `spatial.voronoi` | opérateur | `geo-voronoi.spq` |
| `geo_weights_contig` | `spatial.weights_contig` | opérateur | `geo-stats.spq` |
| `geo_weights_dist` | `spatial.weights_dist` | opérateur | `geo-stats.spq` |
| `geo_weights_knn` | `spatial.weights_knn` | opérateur | `geo-stats.spq` |
| `geo_weights_row` | `spatial.weights_row` | opérateur | `geo-stats.spq` |
| `geo_weights_self` | `spatial.weights_self` | opérateur | `geo-stats.spq` |
| `Geometry` | `spatial.Geometry` | type | `geo-types.spq` |
| `GeometryCollection` | `spatial.GeometryCollection` | type | `geo-types.spq` |
| `LineString` | `spatial.LineString` | type | `geo-types.spq` |
| `MultiLineString` | `spatial.MultiLineString` | type | `geo-types.spq` |
| `MultiPoint` | `spatial.MultiPoint` | type | `geo-types.spq` |
| `MultiPolygon` | `spatial.MultiPolygon` | type | `geo-types.spq` |
| `Point` | `spatial.Point` | type | `geo-types.spq` |
| `Polygon` | `spatial.Polygon` | type | `geo-types.spq` |
| `Position` | `spatial.Position` | type | `geo-types.spq` |
| `st_addbbox` | `spatial.addbbox` | fonction | `st.spq` |
| `st_affine` | `spatial.affine` | fonction | `st-extra.spq` |
| `st_area` | `spatial.area` | fonction | `st.spq` |
| `st_asbinary` | `spatial.asbinary` | fonction | `geo-formats.spq` |
| `st_asencodedpolyline` | `spatial.asencodedpolyline` | fonction | `geo-formats.spq` |
| `st_asencodedpolyline_p` | `spatial.asencodedpolyline_p` | fonction | `geo-formats.spq` |
| `st_asewkb` | `spatial.asewkb` | fonction | `geo-formats.spq` |
| `st_asewkt` | `spatial.asewkt` | fonction | `st-extra.spq` |
| `st_asgeojson` | `spatial.asgeojson` | fonction | `st.spq` |
| `st_asgeojson_digits` | `spatial.asgeojson_digits` | fonction | `st.spq` |
| `st_asgml` | `spatial.asgml` | fonction | `st-extra.spq` |
| `st_asgml_digits` | `spatial.asgml_digits` | fonction | `st-extra.spq` |
| `st_ashexewkb` | `spatial.ashexewkb` | fonction | `geo-formats.spq` |
| `st_askml` | `spatial.askml` | fonction | `st-extra.spq` |
| `st_askml_digits` | `spatial.askml_digits` | fonction | `st-extra.spq` |
| `st_asmvtgeom` | `spatial.asmvtgeom` | fonction | `geo-formats.spq` |
| `st_assvg` | `spatial.assvg` | fonction | `st-extra.spq` |
| `st_assvg_opts` | `spatial.assvg_opts` | fonction | `st-extra.spq` |
| `st_astext` | `spatial.astext` | fonction | `st.spq` |
| `st_azimuth` | `spatial.azimuth` | fonction | `st.spq` |
| `st_centroid` | `spatial.centroid` | fonction | `st.spq` |
| `st_clipbybox2d` | `spatial.clipbybox2d` | fonction | `st-extra.spq` |
| `st_closestpoint` | `spatial.closestpoint` | fonction | `st-extra.spq` |
| `st_collect` | `spatial.collect_geom` | fonction | `st-extra.spq` |
| `st_collect_array` | `spatial.collect_geom_array` | fonction | `st-extra.spq` |
| `st_contains` | `spatial.contains` | fonction | `st.spq` |
| `st_containsproperly` | `spatial.containsproperly` | fonction | `st.spq` |
| `st_convexhull` | `spatial.convexhull` | fonction | `geo-hull.spq` |
| `st_coveredby` | `spatial.coveredby` | fonction | `st.spq` |
| `st_covers` | `spatial.covers` | fonction | `st.spq` |
| `st_dimension` | `spatial.dimension` | fonction | `st.spq` |
| `st_disjoint` | `spatial.disjoint` | fonction | `st.spq` |
| `st_distance` | `spatial.distance` | fonction | `st.spq` |
| `st_distancesphere` | `spatial.distancesphere` | fonction | `st-extra.spq` |
| `st_distancespheroid` | `spatial.distancespheroid` | fonction | `st.spq` |
| `st_dropbbox` | `spatial.dropbbox` | fonction | `st.spq` |
| `st_dwithin` | `spatial.dwithin` | fonction | `st.spq` |
| `st_endpoint` | `spatial.endpoint` | fonction | `st.spq` |
| `st_envelope` | `spatial.envelope` | fonction | `st.spq` |
| `st_expand` | `spatial.expand` | fonction | `st.spq` |
| `st_extent` | `spatial.extent` | fonction | `st-extra.spq` |
| `st_exteriorring` | `spatial.exteriorring` | fonction | `st.spq` |
| `st_flipcoordinates` | `spatial.flipcoordinates` | fonction | `st.spq` |
| `st_force2d` | `spatial.force2d` | fonction | `st.spq` |
| `st_generatepoints` | `spatial.generatepoints` | fonction | `geo-points.spq` |
| `st_geohash` | `spatial.geohash` | fonction | `st-extra.spq` |
| `st_geohash_n` | `spatial.geohash_n` | fonction | `st-extra.spq` |
| `st_geometricmedian` | `spatial.geometricmedian` | fonction | `geo-points.spq` |
| `st_geometryn` | `spatial.geometryn` | fonction | `st.spq` |
| `st_geometrytype` | `spatial.geometrytype` | fonction | `st.spq` |
| `st_geomfromewkb` | `spatial.geomfromewkb` | fonction | `geo-formats.spq` |
| `st_geomfromewkt` | `spatial.geomfromewkt` | fonction | `st-extra.spq` |
| `st_geomfromgeojson` | `spatial.geomfromgeojson` | fonction | `st.spq` |
| `st_geomfromtext` | `spatial.geomfromtext` | fonction | `st-extra.spq` |
| `st_geomfromwkb` | `spatial.geomfromwkb` | fonction | `geo-formats.spq` |
| `st_hasbbox` | `spatial.hasbbox` | fonction | `st.spq` |
| `st_hausdorffdistance` | `spatial.hausdorffdistance` | fonction | `geo-compare.spq` |
| `st_interiorringn` | `spatial.interiorringn` | fonction | `st.spq` |
| `st_intersects` | `spatial.intersects` | fonction | `st.spq` |
| `st_isclosed` | `spatial.isclosed` | fonction | `st.spq` |
| `st_isempty` | `spatial.isempty` | fonction | `st.spq` |
| `st_length` | `spatial.length` | fonction | `st.spq` |
| `st_linefromencodedpolyline` | `spatial.linefromencodedpolyline` | fonction | `geo-formats.spq` |
| `st_linefromencodedpolyline_p` | `spatial.linefromencodedpolyline_p` | fonction | `geo-formats.spq` |
| `st_lineinterpolatepoint` | `spatial.lineinterpolatepoint` | fonction | `st-extra.spq` |
| `st_linelocatepoint` | `spatial.linelocatepoint` | fonction | `geo-lines.spq` |
| `st_linemerge` | `spatial.linemerge` | fonction | `geo-lines.spq` |
| `st_linesubstring` | `spatial.linesubstring` | fonction | `st-extra.spq` |
| `st_longestline` | `spatial.longestline` | fonction | `geo-compare.spq` |
| `st_makeenvelope` | `spatial.makeenvelope` | fonction | `st.spq` |
| `st_makeline` | `spatial.makeline` | fonction | `st.spq` |
| `st_makepoint` | `spatial.makepoint` | fonction | `st.spq` |
| `st_makepolygon` | `spatial.makepolygon` | fonction | `st.spq` |
| `st_maxdistance` | `spatial.maxdistance` | fonction | `geo-compare.spq` |
| `st_minimumboundingcircle` | `spatial.minimumboundingcircle` | fonction | `geo-hull.spq` |
| `st_minimumboundingradius` | `spatial.minimumboundingradius` | fonction | `geo-hull.spq` |
| `st_multi` | `spatial.multi` | fonction | `st.spq` |
| `st_node` | `spatial.node` | fonction | `geo-lines.spq` |
| `st_npoints` | `spatial.npoints` | fonction | `st.spq` |
| `st_numgeometries` | `spatial.numgeometries` | fonction | `st.spq` |
| `st_numinteriorrings` | `spatial.numinteriorrings` | fonction | `st.spq` |
| `st_numpoints` | `spatial.numpoints` | fonction | `st-extra.spq` |
| `st_orientedenvelope` | `spatial.orientedenvelope` | fonction | `geo-hull.spq` |
| `st_perimeter` | `spatial.perimeter` | fonction | `st.spq` |
| `st_point` | `spatial.point` | fonction | `st.spq` |
| `st_pointfromgeohash` | `spatial.pointfromgeohash` | fonction | `st-extra.spq` |
| `st_pointfromgeohash_n` | `spatial.pointfromgeohash_n` | fonction | `st-extra.spq` |
| `st_pointn` | `spatial.pointn` | fonction | `st.spq` |
| `st_polygon` | `spatial.polygon` | fonction | `st-extra.spq` |
| `st_project` | `spatial.project` | fonction | `st.spq` |
| `st_relatematch` | `spatial.relatematch` | fonction | `st.spq` |
| `st_reverse` | `spatial.reverse_geom` | fonction | `st.spq` |
| `st_rotate` | `spatial.rotate` | fonction | `st-extra.spq` |
| `st_rotate_origin` | `spatial.rotate_origin` | fonction | `st-extra.spq` |
| `st_scale` | `spatial.scale` | fonction | `st-extra.spq` |
| `st_segmentize` | `spatial.segmentize` | fonction | `geo-lines.spq` |
| `st_setsrid` | `spatial.setsrid` | fonction | `st.spq` |
| `st_shortestline` | `spatial.shortestline` | fonction | `st-extra.spq` |
| `st_snaptogrid` | `spatial.snaptogrid` | fonction | `st-extra.spq` |
| `st_snaptogrid_origin` | `spatial.snaptogrid_origin` | fonction | `st-extra.spq` |
| `st_snaptogrid_xy` | `spatial.snaptogrid_xy` | fonction | `st-extra.spq` |
| `st_split` | `spatial.split_geom` | fonction | `geo-lines.spq` |
| `st_srid` | `spatial.srid` | fonction | `st.spq` |
| `st_startpoint` | `spatial.startpoint` | fonction | `st.spq` |
| `st_tileenvelope` | `spatial.tileenvelope` | fonction | `geo-formats.spq` |
| `st_transform` | `spatial.transform` | fonction | `st-extra.spq` |
| `st_translate` | `spatial.translate` | fonction | `st-extra.spq` |
| `st_within` | `spatial.within` | fonction | `st.spq` |
| `st_x` | `spatial.x` | fonction | `st.spq` |
| `st_xmax` | `spatial.xmax` | fonction | `st.spq` |
| `st_xmin` | `spatial.xmin` | fonction | `st.spq` |
| `st_y` | `spatial.y` | fonction | `st.spq` |
| `st_ymax` | `spatial.ymax` | fonction | `st.spq` |
| `st_ymin` | `spatial.ymin` | fonction | `st.spq` |
