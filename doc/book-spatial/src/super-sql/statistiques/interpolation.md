# Interpolation

A value at any place, from measures taken at points around it.

**The question.**  Weather stations measure the temperature at a few hundred points; what is it here, where nothing
was measured?  Each method answers with an assumption about how the value varies between the points:

| Method | Intuition | When to use it |
|---|---|---|
| inverse distance weighting ([spatial.idw](../operators/geo_idw.md)) | a weighted mean of the nearby measures, the nearer the heavier | a first estimate, no model to fit; it never goes beyond the highest or lowest measure |
| kriging ([spatial.krige_points](../operators/geo_krige.md)) | weights chosen from how fast the values drift apart with distance (the [variogram](../operators/geo_variogram.md)) | when that drift can be modelled; gives an uncertainty with each estimate |
| thin plate spline ([spatial.tps_points](../operators/geo_tps.md)) | the smoothest surface that passes through the measures, or near them | a smooth field, such as a temperature or an altitude |

All three are reliable between the points and unreliable far from them: an estimate in an area with no station is
an extrapolation, whatever its precision looks like.  The cross-validations ([spatial.krige_cv, spatial.idw_cv](../operators/geo_krige.md))
leave each point out in turn and compare its estimate with its measure: the way to choose between methods on a
given set of points.  On the July 2026 means of the 25 stations within 160 km of Montréal, the root mean square
error of the cross-validation is 0.89 °C for IDW and 0.84 °C for kriging
([geo_krige](../operators/geo_krige.md#common-uses)).

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [spatial.idw](../operators/geo_idw.md) | operator | a value at any place from the points around it | `gstat::idw` |
| [spatial.variogram, spatial.variogram_fit](../operators/geo_variogram.md) | operators | the semivariogram and its model | `gstat::variogram`, `fit.variogram` |
| [spatial.krige_points, spatial.krige_cv, spatial.idw_cv](../operators/geo_krige.md) | operators | a value at any place from the variogram, how sure it is, and which method errs less | `gstat::krige`, `krige.cv` |
| [spatial.tps_points](../operators/geo_tps.md) | operator | a smooth surface through the points, or near them (thin plate spline) | `fields::Tps` |
