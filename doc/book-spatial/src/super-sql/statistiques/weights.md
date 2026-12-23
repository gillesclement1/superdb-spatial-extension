# Spatial Weights

Which units are neighbours, and with what weight: the matrix that every statistic of autocorrelation and of hot spots reads.

| Entry | Kind | What it answers | R |
|---|---|---|---|
| [geo_weights_*](../operators/geo_weights.md) | operators | which units are neighbours, and with what weight | `spdep::poly2nb`, `knn2nb`, `dnearneigh`, `nb2listw` |
| [geo_spatial_lag](../operators/geo_weights.md#geo_spatial_lag) | operator | the weighted sum of the neighbours' values | `spdep::lag.listw` |

## Weights in a table

Every statistic of autocorrelation compares each unit with its neighbours.  The neighbours and their weights are a
**spatial weights matrix**, almost all zeros; the extension keeps only its non-zero cells, as rows `{wid, i, j, w}`
of one table, `geo_weights`, shared by every matrix of the database: `wid` names the matrix, `j` is a neighbour of
`i` and `w` its weight.  It is R's `listw` object as a table: built once, kept, read by every statistic, and
inspected with ordinary queries.  An id without a row is an **island**, a unit without neighbours.

The statistics read rows `{id, v}` (a unit and its value) and the name of a matrix.  Only the pairs whose two ends
are among the rows count: a filter on the values is a filter on the matrix too (but the row sums of standardised
weights are not recomputed: standardise after choosing the units, see [geo_weights_row](../operators/geo_weights.md#geo_weights_row)).
