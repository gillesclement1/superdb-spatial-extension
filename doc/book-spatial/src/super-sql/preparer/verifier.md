# Checking and Cleaning

Before a layer is prepared, its polygons should be valid, and often lighter.

**Under `super db` only.**  [geo_validate](../operators/geo_validate.md) and the steps of [geo_simplify](../operators/geo_simplify.md) read tables of the database (geo_v*, geo_dp_*): they run under
`super db`, and under `super -c` the query stops with an error (see
[Queries on Files, Queries on a Database](../queries.md#queries-on-files-queries-on-a-database)).

| Entry | Kind | What it does |
|---|---|---|
| [geo_validate](../operators/geo_validate.md) | operator | validity of each polygon, with the reason, and simplicity |
| [geo_simplify](../operators/geo_simplify.md) | operator | Douglas-Peucker simplification; shared boundaries stay shared |
