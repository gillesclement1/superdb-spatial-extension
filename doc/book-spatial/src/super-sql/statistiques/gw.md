# Geographically Weighted Models

Means, correlations and regressions whose values vary from place to place.

**Why the relation may vary.**  A global regression gives one slope for the whole territory: house prices rise by so
much per room.  The relation may not be the same everywhere: a room may count more in the city than in the
country.  A geographically weighted model fits one regression per place, with the observations weighted by their
distance to it: a slope per place, which can be mapped.  The bandwidth decides how local "local" is.  A local
slope that changes from place to place is not, alone, proof of a real difference: neighbouring estimates share most
of their data, and the pages give the diagnostics.

**Prerequisites.**  Linear regression (coefficients, residuals, R²); the pages explain the geographic weighting.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [spatial.gwss](../operators/geo_gwss.md) | operator | local means, spreads and correlations | `GWmodel::gwss` |
| [spatial.gwr, spatial.gwr_bw](../operators/geo_gwr.md) | operators | a regression whose slopes vary in space, and its bandwidth | `GWmodel::gwr.basic`, `bw.gwr` |
