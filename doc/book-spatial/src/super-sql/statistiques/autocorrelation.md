# Spatial Autocorrelation

Are similar values next to each other, over the whole map and around each unit?

**Why it matters.**  Most statistics assume that observations are independent.  Places are not: neighbouring
areas share their roads, their economy and their climate, and their values tend to be alike.  Autocorrelation
measures how much.  A *global* statistic gives one number for the whole map (are similar values clustered, in
general?); a *local* one gives a number per area (is this area like its neighbours?).  A local result describes an
area and its neighbourhood; it does not generalise to the territory.  Read [Spatial Weights](weights.md) first:
"neighbour" is defined there.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [spatial.moran, spatial.lisa](../operators/geo_moran.md) | operators | global and local spatial autocorrelation | `spdep::moran.test`, `localmoran` |
| [spatial.moran_mc, spatial.lisa_perm](../operators/geo_moran_mc.md) | operators | the same, p-values by permutation (reproducible from a seed) | `spdep::moran.mc`, `localmoran_perm` |
| [spatial.geary](../operators/geo_geary.md) | operator | autocorrelation from the differences between neighbours | `spdep::geary.test` |
| [spatial.joincount](../operators/geo_joincount.md) | operator | units of the same category side by side | `spdep::joincount.test` |
| [spatial.lee](../operators/geo_lee.md) | operator | two values varying together across neighbourhoods | `spdep::lee.test` |
