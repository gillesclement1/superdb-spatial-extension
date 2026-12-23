# Interpolation

A value at any place, from measures taken at points around it.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [geo_idw](../operators/geo_idw.md) | operator | a value at any place from the points around it | `gstat::idw` |
| [geo_variogram, geo_variogram_fit](../operators/geo_variogram.md) | operators | the semivariogram and its model | `gstat::variogram`, `fit.variogram` |
| [geo_krige_points, geo_krige_cv, geo_idw_cv](../operators/geo_krige.md) | operators | a value at any place from the variogram, how sure it is, and which method errs less | `gstat::krige`, `krige.cv` |
| [geo_tps_points](../operators/geo_tps.md) | operator | a smooth surface through the points, or near them (thin plate spline) | `fields::Tps` |
