# Queries

A spatial query is a SuperSQL [query](https://superdb.org/super-sql/queries.html)
whose declarations come from the library files.

## Including the Library

The `-I` option of `super` reads a file of declarations before the query
given with `-c`.  It may be repeated; a file needs the files whose functions it
uses, in any order (see the table in
[Installation](../getting-started/install.md#the-library), and `lib/DEPENDS`):

```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -c "<query>" <input>
```

A query of your own may also go in a file, after its declarations, and be
included the same way:

```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I my-query.spq <input>
```

## Pipes and SQL

The functions work in any expression, in pipe syntax or in SQL.  The
examples below run in the directory of the library files, on the
three areas of [Where Are You?](../getting-started/where-are-you.md):

```mdtest-input areas.json
{"name":"Old Town","geometry":{"type":"Polygon","coordinates":[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]}}
{"name":"Harbour","geometry":{"type":"Polygon","coordinates":[[[-71.200,46.808],[-71.190,46.808],[-71.190,46.818],[-71.200,46.818],[-71.200,46.808]]]}}
{"name":"Plains","geometry":{"type":"Polygon","coordinates":[[[-71.230,46.795],[-71.215,46.795],[-71.215,46.808],[-71.230,46.808],[-71.230,46.795]]]}}
```
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "SELECT name, round(st_area(geometry) / 1e4) AS hectares ORDER BY hectares DESC" ~/areas.json
```
```mdtest-output
{name:"Plains",hectares:165.}
{name:"Old Town",hectares:127.}
{name:"Harbour",hectares:85.}
```
Plains is the largest: 0.015° wide like Old Town, and 0.013° tall against
0.010°.  `round` keeps a `float64`, which `-s` prints with a trailing dot.

The operators are pipe stages.  Each takes rows of a documented shape and
emits rows of another, so they compose with SuperSQL's own operators:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "values {pid:name, geometry} | geo_area | sort -r a | head 2 | values {name:pid, hectares:round(a / 1e4)}" ~/areas.json
```
```mdtest-output
{name:"Plains",hectares:165.}
{name:"Old Town",hectares:127.}
```
`geo_area` returns only `{pid, a}`, the same square metres as `st_area`,
which is why the name travels as `pid`.  A null or empty geometry gives no
row rather than an error, so the output can have fewer rows than the input.

## Queries on Files, Queries on a Database

Scalar functions, and operators that handle one row at a time
([geo_area](operators/geo_area.md),
[geo_point_on_surface](operators/geo_point_on_surface.md)), run with
`super` on files and standard input.

Operators that relate layers ([geo_locate](operators/geo_locate.md),
[geo_relate](operators/geo_relate.md),
[geo_de9im_staged](operators/geo_de9im.md),
[geo_intersection_area](operators/geo_intersection_area.md),
[geo_validate](operators/geo_validate.md)) read tables prepared in a
[SuperDB database](https://superdb.org/database/intro.html) and run with
`super db`.  They follow four steps:

1. create the tables, once, with `super db create`;
2. load the layers;
3. prepare each layer with a [geo_prepare](operators/geo_prepare.md)
   operator, which loads its edges, bands and boxes into the tables;
4. query: the operator takes the layer names as arguments, for instance
   `geo_locate 'regions'`.

Steps 1 to 3 build the equivalent of a spatial index (see
[Prepared Datasets as a Spatial Index](../postgis.md#prepared-datasets-as-a-spatial-index)).
They are repeated only when a layer changes.  Each operator page shows the
four steps on a small example.

These operators read the tables always on the branch `main` of the database (`from <table>@main`).  Under
`super -c`, which has no database, the query stops before it reads anything, and the first line of the error is

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
current directory instead, and reread it once per input row: wrong results ([Changes](../changes.md)).  The
introduction of each family lists its operators that read tables.

## Errors

A function given a value it cannot handle returns an
[error value](https://superdb.org/super-sql/types/error.html) that carries
the input, rather than `NULL`, so a query can find the faulty rows with
`is_error` or `has_error`, and the others go through.
