# Changes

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
with one error.

**Emerging hot spots: ArcGIS's rules.**  geo_emerging_hotspots classes the places by ArcGIS Pro's definitions;
geo_emerging_hotspots_rules with `"sfdep"` keeps sfdep's rules, quirks included, to compare with R (a weakening
cold spot is an intensifying hot spot there).
