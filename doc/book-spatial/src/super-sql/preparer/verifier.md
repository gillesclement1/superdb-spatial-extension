# Checking and Cleaning

Before a layer is prepared, its polygons should be valid, and often lighter.

**Under `super db` only, on the branch `main`.**  [geo_validate](../operators/geo_validate.md) and the steps of [geo_simplify](../operators/geo_simplify.md) read tables of the database (geo_v*, geo_dp_*), always
on its branch `main` (`from <table>@main`).  They run only under `super db`; under `super -c` the query stops
before it reads anything, and the first line of the error is

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
current directory instead, and reread it once per input row: wrong results ([Changes](../../changes.md)).

| Entry | Kind | What it does |
|---|---|---|
| [geo_validate](../operators/geo_validate.md) | operator | validity of each polygon, with the reason, and simplicity |
| [geo_simplify](../operators/geo_simplify.md) | operator | Douglas-Peucker simplification; shared boundaries stay shared |
