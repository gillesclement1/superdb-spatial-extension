# From GeoJSON to a Layer

**The problem.**  Open data portals, Données Québec among them, publish layers as GeoJSON files.  A developer
who opens one finds a single JSON document, and wants rows: one school, one municipality, one road per row, with
its attributes and its geometry side by side.

## Three Levels

[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946) (RFC 7946) nests three kinds of objects:
- a **Geometry**: the shape alone, `{type:"Point", coordinates:[-71.208, 46.813]}`, one of the seven kinds of the
  [previous page](adm-values.md);
- a **Feature**: one thing of the world, its attributes in a `properties` record and its shape in a `geometry`
  member, `{type:"Feature", properties:{name:"School A"}, geometry:{…}}`;
- a **FeatureCollection**: all the features of a layer in one array, `{type:"FeatureCollection", features:[…]}`.

These levels resemble those of ordinary data, and the resemblance helps, as long as it is taken as an analogy and
not as an equivalence:

| Ordinary data | GeoJSON | Where the analogy stops |
|---|---|---|
| a value | a coordinate | a coordinate means something only with its partner and its reference system: `-71.208` alone is not a place |
| a record, a row | a Feature | the attributes are one level down, in `properties`, and the geometry is a nested value, not a column |
| a table, a collection | a FeatureCollection | it is one JSON document: nothing can be read until its closing bracket, and every feature can have different properties |

## A FeatureCollection as Rows

Three schools, as a portal would publish them, in `schools.geojson`:

```mdtest-input schools.geojson
{"type":"FeatureCollection","features":[
{"type":"Feature","properties":{"name":"School A","level":"primary"},"geometry":{"type":"Point","coordinates":[-71.208,46.813]}},
{"type":"Feature","properties":{"name":"School B","level":"secondary"},"geometry":{"type":"Point","coordinates":[-71.195,46.812]}},
{"type":"Feature","properties":{"name":"School C","level":"primary"},"geometry":{"type":"Point","coordinates":[-71.222,46.801]}}
]}
```

SuperDB reads the file as one value.  `unnest features` turns the array into one row per feature, and
`{...properties, geometry}` lifts the attributes beside the geometry:

```mdtest-command dir=lib
super -s -i json -c "unnest features | values {...properties, geometry}" ~/schools.geojson
```
```mdtest-output
{name:"School A",level:"primary",geometry:{type:"Point",coordinates:[-71.208,46.813]}}
{name:"School B",level:"secondary",geometry:{type:"Point",coordinates:[-71.195,46.812]}}
{name:"School C",level:"primary",geometry:{type:"Point",coordinates:[-71.222,46.801]}}
```

That is a layer: ordinary records, with a `geometry` field beside the others.  Nothing was flattened: the geometry
stays one value, with its nested arrays, and the next query can filter on an attribute and test the shape in the
same expression.  The primary schools that lie in a small rectangle, the geometries typed on the way in:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -i json -c "
  unnest features
  | values {...properties, geometry:geo_typed(geometry)}
  | where level == 'primary'
  | values {name, in_rectangle:st_within(geometry, st_makeenvelope(-71.215, 46.808, -71.2, 46.818))}" ~/schools.geojson
```
```mdtest-output
{name:"School A",in_rectangle:true}
{name:"School C",in_rectangle:false}
```

## One Feature per Line

A FeatureCollection must be read whole before its first feature is usable.  *GeoJSONSeq* (RFC 8142) writes one
Feature per line instead, so that a layer can be read, filtered and written as a stream, the way newline-delimited
JSON is.  It is the exchange format the book recommends; GDAL's `ogr2ogr` converts the other formats to it, and
[File Formats](../super-sql/preparer/formats.md) gives the commands.

To write a layer back as GeoJSON, rebuild the Feature, and turn a typed geometry back into its GeoJSON form with
`geo_untyped`:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -i json -c "
  unnest features
  | values {type:'Feature', properties:{name:properties.name}, geometry:geo_untyped(geo_typed(geometry))}
  | head 1" ~/schools.geojson
```
```mdtest-output
{type:"Feature",properties:{name:"School A"},geometry:{type:"Point",coordinates:[-71.208,46.813]}}
```

See also: [File Formats](../super-sql/preparer/formats.md) (GeoJSONSeq, GDAL, WKT and WKB),
[Queries on Typed Geometries](../super-sql/typed-geometries.md), feature and layer in the
[Glossary](../glossary.md#data).

Next: [Relations](relations.md).
