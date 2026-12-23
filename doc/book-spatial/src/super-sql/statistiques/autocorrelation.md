# Spatial Autocorrelation

Are similar values next to each other, over the whole map and around each unit?

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [geo_moran, geo_lisa](../operators/geo_moran.md) | operators | global and local spatial autocorrelation | `spdep::moran.test`, `localmoran` |
| [geo_moran_mc, geo_lisa_perm](../operators/geo_moran_mc.md) | operators | the same, p-values by permutation (reproducible from a seed) | `spdep::moran.mc`, `localmoran_perm` |
| [geo_geary](../operators/geo_geary.md) | operator | autocorrelation from the differences between neighbours | `spdep::geary.test` |
| [geo_joincount](../operators/geo_joincount.md) | operator | units of the same category side by side | `spdep::joincount.test` |
| [geo_lee](../operators/geo_lee.md) | operator | two values varying together across neighbourhoods | `spdep::lee.test` |
