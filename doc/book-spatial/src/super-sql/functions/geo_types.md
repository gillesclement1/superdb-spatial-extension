# Typed and GeoJSON Forms

*Functions*

move a geometry, a Feature or a FeatureCollection between the GeoJSON form and the typed form, and read the kind
and the parts of a geometry in either form

## Synopsis

```
geo_typed(g geometry) -> geometry (typed)
geo_untyped(g geometry) -> geometry (GeoJSON)
geo_typed_as(g record, kind string) -> geometry (typed)
geo_typed_feature(f record) -> record
geo_untyped_feature(f record) -> record
geo_typed_collection(fc record) -> record
geo_untyped_collection(fc record) -> record
geo_kind(g geometry) -> string
geo_coords(g geometry) -> array
geo_parts(g geometry) -> [geometry]
geo_foreign(g geometry) -> record
```

Library: `geo-types.spq`.  PostGIS equivalents: none for the forms (PostGIS has one `geometry` type);
`ST_GeometryType(geom)` and `ST_Dump(geom)` for `geo_kind` and `geo_parts`.

## Description

A geometry has two forms (see [Queries on Typed Geometries](../typed-geometries.md)): the GeoJSON form, a record
whose kind is the string of its `type` field, and the typed form, a value of a named type per kind (`Point` …
`GeometryCollection`), whose kind is the name of its type and whose coordinates are `float64`.  Every function of
the extension takes either form.  `geo_typed` and `geo_untyped` move one geometry between them, and
`geo_foreign` reads the members of a geometry that GeoJSON does not define (`crs`, …); the
[Queries on Typed Geometries](../typed-geometries.md) page shows them.  This page gives the others.

A value that is not a valid geometry gives an error, `{message, on}`, never a crash; null gives null.

<a id="geo_typed_as"></a>`geo_typed_as(g, kind)` types a geometry whose kind is known but not written in it: a
column of one kind read back from Parquet or Arrow (`{coordinates, bbox}`: neither format keeps a named type nor a
union), or a record built by hand.  `kind` is a GeoJSON type name; a null `bbox` is read as none; a geometry
already typed comes back as it is, with its own kind.

<a id="geo_typed_feature"></a>`geo_typed_feature(f)` types the geometry of a GeoJSON Feature (a null geometry
stays null), keeps `id`, `bbox`, `properties` and every other member in its place, and drops the `type` field
`"Feature"`; a missing `properties` becomes null.  A Feature is not a named type: SuperDB has no type for "any
properties", so the result is a plain record whose `geometry` is typed.

<a id="geo_untyped_feature"></a>`geo_untyped_feature(f)` writes it back: the field `type:"Feature"` first, then
the members in their order, the geometry in the GeoJSON form.

<a id="geo_typed_collection"></a>`geo_typed_collection(fc)` types every feature of a FeatureCollection, as
`geo_typed_feature`, and keeps its other members; if a feature is not valid, the result is the error of the first
such feature.

<a id="geo_untyped_collection"></a>`geo_untyped_collection(fc)` writes it back, `type:"FeatureCollection"` first
and every feature with `type:"Feature"`.

<a id="geo_kind"></a>`geo_kind(g)` is the kind of a geometry, `"Point"` to `"GeometryCollection"`, in either
form: the `type` field of the GeoJSON form, the name of the type of the typed form.  A query that must run on both
forms asks `geo_kind(g)`, never `g.type` (which the typed form does not have).

<a id="geo_coords"></a>`geo_coords(g)` is the `coordinates` array of a geometry that is not a collection, in either
form; a GeometryCollection gives an error that points to `geo_parts`.

<a id="geo_parts"></a>`geo_parts(g)` is the array of the parts of a geometry, each in the form of `g`: the members
of a GeometryCollection, the points, lines or polygons of a Multi kind, a single geometry as an array of itself.

On a typed layer of several kinds, the type checker of SuperDB refuses a field that only some kinds have, such as
`coordinates`; `geo_kind`, `geo_coords` and `geo_parts` never raise that error (see
[The Type Checker and the Union of Kinds](../typed-geometries.md#the-type-checker-and-the-union-of-kinds)).

## Examples

---

A column without its `type` field, typed as a LineString and as a MultiPoint (the two kinds share one shape of
coordinates, so the kind must be given):

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed_as({coordinates:[[-71.3,46.8],[-71.2,46.9]]}, 'LineString'), geo_typed_as({coordinates:[[-71.3,46.8],[-71.2,46.9]]}, 'MultiPoint')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::LineString
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::MultiPoint
```

---

A Feature, typed, then written back:

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed_feature({type:'Feature', id:7, geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:{name:'Québec'}})"
super -I geo-types.spq -j -c "values geo_untyped_feature(geo_typed_feature({type:'Feature', id:7, geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:{name:'Québec'}}))"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{id:7,geometry:{coordinates:[-71.2,46.8]}::Point,properties:{name:"Québec"}}
{"type":"Feature","id":7,"geometry":{"type":"Point","coordinates":[-71.2,46.8]},"properties":{"name":"Québec"}}
```

---

A FeatureCollection, one feature without a geometry, typed and written back; then one whose point has a single
number, refused:

```mdtest-command dir=lib
super -I geo-types.spq -j -c "values geo_untyped_collection(geo_typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:null}, {type:'Feature', geometry:null, properties:{n:2}}]}))"
super -I geo-types.spq -s -c "values geo_typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2]}, properties:null}]})"
```
```mdtest-output
{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"Point","coordinates":[-71.2,46.8]},"properties":null},{"type":"Feature","geometry":null,"properties":{"n":2}}]}
error({message:"geo_typed: not a valid Point",on:{type:"Point",coordinates:[-71.2]}})
```

---

The kind, in both forms, of null and of a type GeoJSON does not define:

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_kind({type:'MultiPolygon', coordinates:[]}), geo_kind(geo_typed({type:'LineString', coordinates:[[0,0],[1,1]]})), geo_kind(null), geo_kind({type:'Circle', coordinates:[0,0]})"
```
```mdtest-output
"MultiPolygon"
"LineString"
null
error({message:"geo_typed: unknown geometry type",on:{type:"Circle",coordinates:[0,0]}})
```

---

The parts of a MultiPoint, in the form of the argument:

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_parts({type:'MultiPoint', coordinates:[[-71.2,46.8],[-71.1,46.9]]})"
super -I geo-types.spq -s -c "values geo_parts(geo_typed({type:'MultiPoint', coordinates:[[-71.2,46.8],[-71.1,46.9]]}))"
```
```mdtest-output
[{type:"Point",coordinates:[-71.2,46.8]},{type:"Point",coordinates:[-71.1,46.9]}]
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
[{coordinates:[-71.2,46.8]}::Point,{coordinates:[-71.1,46.9]}::Point]
```

## See also

- [Queries on Typed Geometries](../typed-geometries.md), [Types](../types.md), [Migrating to 2.0](../../migration-2.0.md)
- [st_geometrytype, st_numgeometries, st_geometryn](st_accessors.md): the PostGIS names, which also take either form
- [Geometries as ADM Values](../../geospatial/adm-values.md), a first reading
