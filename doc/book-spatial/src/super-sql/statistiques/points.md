# Point Patterns

Where a set of points is, how spread out, where it is dense, and whether its points cluster more than chance would put them.

**From describing to testing.**  The first operators describe a set of points: its centre (the mean of the
positions, not the centroid of a geometry), how far the points spread, and where they are dense, as a smooth surface
in points per km² (a density, not a probability).  The others test a pattern against *complete spatial randomness*,
points thrown independently and uniformly over the area: are they closer together (clustered), or more evenly
spaced (regular), than chance would put them?  The answer depends on the area of study, and, for density and Ripley's
K, on the scale: the bandwidth or the distance.  Compute at more than one.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [geo_mean_center, geo_std_distance, geo_std_ellipse](../operators/geo_centrography.md) | operators | centre, spread and direction of points | `aspace::calc_mnc`, `calc_sdd`, `calc_sde` |
| [geo_kde, geo_kde_sum, geo_kde_bandwidth](../operators/geo_kde.md) | operators | density of points (quartic kernel) | `spatstat::density.ppp`, `bw.scott`, `bw.nrd0` |
| [geo_clark_evans](../operators/geo_clark_evans.md) | operator | clustered, random or regular points | `spatstat::clarkevans.test` |
| [geo_kest](../operators/geo_kest.md) | operator | the same at each distance, with edge corrections (Ripley's K and L) | `spatstat::Kest`, `Lest` |
| [geo_quadrat_test](../operators/geo_quadrat_test.md) | operator | points spread evenly over a grid of quadrats, or not | `spatstat::quadrat.test` |
| [geo_relrisk, geo_relrisk_bw](../operators/geo_relrisk.md) | operators | where cases are more frequent than controls, and the bandwidth | `spatstat::relrisk`, `bw.relrisk` |
