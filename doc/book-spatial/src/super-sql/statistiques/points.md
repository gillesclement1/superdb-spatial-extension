# Point Patterns

Where a set of points is, how spread out, where it is dense, and whether its points cluster more than chance would put them.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [geo_mean_center, geo_std_distance, geo_std_ellipse](../operators/geo_centrography.md) | operators | centre, spread and direction of points | `aspace::calc_mnc`, `calc_sdd`, `calc_sde` |
| [geo_kde, geo_kde_sum, geo_kde_bandwidth](../operators/geo_kde.md) | operators | density of points (quartic kernel) | `spatstat::density.ppp`, `bw.scott`, `bw.nrd0` |
| [geo_clark_evans](../operators/geo_clark_evans.md) | operator | clustered, random or regular points | `spatstat::clarkevans.test` |
| [geo_kest](../operators/geo_kest.md) | operator | the same at each distance, with edge corrections (Ripley's K and L) | `spatstat::Kest`, `Lest` |
| [geo_quadrat_test](../operators/geo_quadrat_test.md) | operator | points spread evenly over a grid of quadrats, or not | `spatstat::quadrat.test` |
| [geo_relrisk, geo_relrisk_bw](../operators/geo_relrisk.md) | operators | where cases are more frequent than controls, and the bandwidth | `spatstat::relrisk`, `bw.relrisk` |
