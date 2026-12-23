# Changes

## Version 2.0: named types for the kinds of geometry

The kinds of geometry have their own named types, in a new file, `geo-types.spq`, which almost every file now needs:
add `-I geo-types.spq` to a command that lists its files (see [Migrating to 2.0](migration-2.0.md)).  Every function
and operator takes a geometry in either form, GeoJSON or typed, and a geometry computed from an argument has the
form of that argument: a query on GeoJSON layers gives the same JSON as before.  `geo_typed` and `geo_untyped` (and
their Feature and FeatureCollection forms) go from one form to the other and back, foreign members included;
`geo_typed_as` types a column read back from Parquet or Arrow; `geo_kind`, `geo_coords`, `geo_parts` and
`geo_foreign` read a geometry in either form (see [Queries on Typed Geometries](super-sql/typed-geometries.md)).
A layer stored typed takes half the memory for polygons; the functions take the same time on either form.

**Stricter on input.**  A value that is not a valid geometry gives the error of `geo_typed`, `{message, on}`, in
every function, where 1.x computed something or failed further on: coordinates of the wrong depth, strings, booleans
or nulls.  A malformed bbox (not an array of numbers) makes the geometry refused, more strictly than PostGIS, which
ignores it; a `null` bbox is read as none, on a geometry, a Feature or a FeatureCollection alike.  A member `coordinates` in a GeometryCollection, or `geometries` in another
kind, is refused (RFC 7946, section 7.1) instead of being dropped; a `null` one is read as none (Parquet writes the
members a row lacks as null).

**Other changes.**  In SUP output, a geometry computed from a GeoJSON argument has float64 coordinates (`[0.,0.]`
where 1.x printed `[0,0]`).  The writers give null for null, as PostGIS.  `st_node` and `st_split` refuse a geometry
that is not linear; `st_makeline` takes two points; `st_geometryn` out of range gives null; an empty geometry has its
WKB, and an empty polygon contains, intersects and is within nothing (false); `st_asewkt` writes a nested
GeometryCollection.

**Constructors return the typed form.**  The constructors and readers (`st_point`, `st_makepoint`, `st_makeenvelope`,
`st_geomfromtext`, `st_geomfromwkb`, `st_geomfromgeojson`, `geo_fromflatgeobuf`, `geo_from_geoarrow`, …) and the
operators that build geometries from numbers (`geo_hex_bin`, `geo_square_grid`, …) return the typed form, with the
same coordinates; GeoJSON for the outside goes through `geo_untyped` or `st_asgeojson` (see
[What the constructors return](migration-2.0.md#what-the-constructors-return)).  `geoarrow.spq` now needs
`geo-types.spq`.

**Areas give the same bytes on every run.**  `geo_intersection_area`, `geo_area_shares`, `geo_length_in` and
`geo_area` sum their pieces sorted, then pairwise: before, the order of the rows after a join could change the last
digits from one run to the next (about 1e-12 relative).  Their rows come in the order of `a, b`.

## Spatial statistics, lot 2

New operators, each checked against R: [geo_moran_mc, geo_lisa_perm](super-sql/operators/geo_moran_mc.md) (spdep),
[geo_kest](super-sql/operators/geo_kest.md) and [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md)
(spatstat), [geo_geary](super-sql/operators/geo_geary.md), [geo_joincount](super-sql/operators/geo_joincount.md)
and [geo_lee](super-sql/operators/geo_lee.md) (spdep), [geo_idw, geo_idw_points](super-sql/operators/geo_idw.md) and
[geo_variogram, geo_variogram_fit](super-sql/operators/geo_variogram.md) (gstat),
[geo_gwss](super-sql/operators/geo_gwss.md) and [geo_gwr, geo_gwr_bw](super-sql/operators/geo_gwr.md) (GWmodel),
[geo_emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md) (sfdep), and the chi-squared distribution
([geo_chisq_sf, geo_chisq_cdf](super-sql/functions/geo_norm.md#the-chi-squared-distribution)).

**Planar operators: metres only.**  The operators that project the points to an EPSG
([geo_kest](super-sql/operators/geo_kest.md), [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md),
[geo_variogram](super-sql/operators/geo_variogram.md) and [geo_idw_points](super-sql/operators/geo_idw.md)) take a
projection in metres, such as Quebec Lambert (32198), MTM or UTM; an EPSG in degrees (4326, 4269, 4617) is refused
with one error, and so is Web Mercator (3857): its scale is 1 / cos(latitude), its areas 2.1 times too large in
Quebec.

**Emerging hot spots: ArcGIS's rules.**  geo_emerging_hotspots classes the places by ArcGIS Pro's definitions;
geo_emerging_hotspots_rules with `"sfdep"` keeps sfdep's rules, quirks included, to compare with R (a weakening
cold spot is an intensifying hot spot there).

**Non-finite values refused.**  A value +Inf or -Inf, or beyond ±1e150 where it enters sums of squares (a square
overflows float64), is given back as an error and left out, as NaN already was; a statistic that is not a finite
number gives an error, never a rank or a p-value.  Weights that sum to 0 (S0 = 0) are refused by geo_moran_mc and
geo_geary; in geo_lisa_perm, a unit whose weights are all 0 is an island (p_sim null).  No output of geo_moran,
geo_lisa, geo_gi, geo_gi_star, geo_geary, geo_joincount or geo_lee holds a NaN or an infinite number: such a
statistic (subnormal weights, for one) is one error.  Weights so small that their squares are subnormal (a sum of
squares below 2.2e-308, from weights below about 1.5e-154) are refused: by geo_moran and geo_geary as one error
(S1), by geo_lisa, geo_lisa_perm and geo_gi for each unit concerned (they gave a variance 0, or a z from a few
digits, without an error); geo_gi_star, which adds the weight 1 of the unit itself, is computed.  The values are brought near 1 by a power of 2 before their
squares and fourth powers are summed: the statistics, which do not depend on the scale, are the same to the bit,
and values near 1e80 or 1e-200 no longer overflow or underflow (geo_lee gave L = 0 from about 1e78, geo_moran and
geo_geary a variance NaN at 1e80).

**Published operators of lot 1 that now refuse +Inf and -Inf**, as they refused NaN: [geo_moran, geo_lisa,
geo_gi and geo_gi_star](super-sql/operators/geo_moran.md) (and the values beyond ±1e150), and, through `_gp_xy` and
`_gp_num`, [geo_mean_center](super-sql/operators/geo_centrography.md) and the other centrographic operators, and the
KDE ([geo_kde, geo_kde_sum, geo_kde_bandwidth](super-sql/operators/geo_kde.md)), for their coordinates, weights and
parameters.  The row at fault is an error, and the others are computed.  For one, geo_gi_star on 1, 2, 4, 3, 6, +Inf
over a chain gave, on every row, `e_g:NaN` and `var_g:NaN` (and `g:NaN` on two), with null z and p; it now gives an
error for the sixth row and, for the five others, their statistics computed without it.

**Fixed in lot 1.**  [geo_weights_row](super-sql/operators/geo_weights.md) gave w 0 for integer weights (an integer
division); it now gives w / (sum of the row) as a float.

**Results reproducible to the last bit.**  The statistics of lot 1 ([geo_moran, geo_lisa, geo_gi,
geo_gi_star](super-sql/operators/geo_moran.md)) and of lot 2 could change in their last digit from one run to the
next on the same data: a floating-point sum depends on its order, and the order of a join's output and the
batching of the rows change between runs (the engine's sum also depends on the batching).  geo_geary and geo_lee
gave two or three different outputs in 30 runs on the 1,281 municipalities of Quebec.  The extension now sorts
before every sum that follows a join or a fork and adds the values pairwise, in that order, itself: the same query
on the same data gives the same bytes, on every run.  The values move by a few parts in 1e11 at most from those of the
previous versions (1.1e-11 for geo_lisa on the municipalities), the effect of the new order of the additions; a test runs the operators many times on
one layer and compares the outputs.
