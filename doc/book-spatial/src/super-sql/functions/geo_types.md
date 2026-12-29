# Typed and GeoJSON Forms

*Functions*

move a geometry, a Feature or a FeatureCollection between the GeoJSON form and the typed form, and read the kind
and the parts of a geometry in either form

## Synopsis

```
spatial.typed(g geometry) -> geometry (typed)
spatial.untyped(g geometry) -> geometry (GeoJSON)
spatial.typed_as(g record, kind string) -> geometry (typed)
spatial.typed_feature(f record) -> record
spatial.untyped_feature(f record) -> record
spatial.typed_collection(fc record) -> record
spatial.untyped_collection(fc record) -> record
spatial.kindof(g geometry) -> string
spatial.coords(g geometry) -> array
spatial.parts(g geometry) -> [geometry]
spatial.foreign(g geometry) -> record
```

Library: `geo-types.spq`.  PostGIS equivalents: none for the forms (PostGIS has one `geometry` type);
`ST_GeometryType(geom)` and `ST_Dump(geom)` for `spatial.kindof` and `spatial.parts`.

## Description

A geometry has two forms (see [Queries on Typed Geometries](../typed-geometries.md)): the GeoJSON form, a record
whose kind is the string of its `type` field, and the typed form, a value of a named type per kind (`Point` …
`GeometryCollection`), whose kind is the name of its type and whose coordinates are `float64`.  Every function of
the extension takes either form.  `spatial.typed` and `spatial.untyped` move one geometry between them, and
`spatial.foreign` reads the members of a geometry that GeoJSON does not define (`crs`, …); the
[Queries on Typed Geometries](../typed-geometries.md) page shows them.  This page gives the others.

A value that is not a valid geometry gives an error, `{message, on}`, never a crash; null gives null.

<a id="geo_typed_as"></a>`spatial.typed_as(g, kind)` types a geometry whose kind is known but not written in it: a
column of one kind read back from Parquet or Arrow (`{coordinates, bbox}`: neither format keeps a named type nor a
union), or a record built by hand.  `kind` is a GeoJSON type name; a null `bbox` is read as none; a geometry
already typed comes back as it is, with its own kind.

<a id="geo_typed_feature"></a>`spatial.typed_feature(f)` types the geometry of a GeoJSON Feature (a null geometry
stays null), keeps `id`, `bbox`, `properties` and every other member in its place, and drops the `type` field
`"Feature"`; a missing `properties` becomes null.  A Feature is not a named type: SuperDB has no type for "any
properties", so the result is a plain record whose `geometry` is typed.

<a id="geo_untyped_feature"></a>`spatial.untyped_feature(f)` writes it back: the field `type:"Feature"` first, then
the members in their order, the geometry in the GeoJSON form.

<a id="geo_typed_collection"></a>`spatial.typed_collection(fc)` types every feature of a FeatureCollection, as
`spatial.typed_feature`, and keeps its other members; if a feature is not valid, the result is the error of the first
such feature.

<a id="geo_untyped_collection"></a>`spatial.untyped_collection(fc)` writes it back, `type:"FeatureCollection"` first
and every feature with `type:"Feature"`.

<a id="geo_kind"></a>`spatial.kindof(g)` is the kind of a geometry, `"Point"` to `"GeometryCollection"`, in either
form: the `type` field of the GeoJSON form, the name of the type of the typed form.  A query that must run on both
forms asks `spatial.kindof(g)`, never `g.type` (which the typed form does not have).

<a id="geo_coords"></a>`spatial.coords(g)` is the `coordinates` array of a geometry that is not a collection, in either
form; a GeometryCollection gives an error that points to `spatial.parts`.

<a id="geo_parts"></a>`spatial.parts(g)` is the array of the parts of a geometry, each in the form of `g`: the members
of a GeometryCollection, the points, lines or polygons of a Multi kind, a single geometry as an array of itself.

On a typed layer of several kinds, the type checker of SuperDB refuses a field that only some kinds have, such as
`coordinates`; `spatial.kindof`, `spatial.coords` and `spatial.parts` never raise that error (see
[The Type Checker and the Union of Kinds](../typed-geometries.md#the-type-checker-and-the-union-of-kinds)).

## Examples

---

A column without its `type` field, typed as a LineString and as a MultiPoint (the two kinds share one shape of
coordinates, so the kind must be given):

```mdtest-command dir=lib
super -s -c "import spatial values spatial.typed_as({coordinates:[[-71.3,46.8],[-71.2,46.9]]}, 'LineString'), spatial.typed_as({coordinates:[[-71.3,46.8],[-71.2,46.9]]}, 'MultiPoint')"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.LineString"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::spatial.LineString
type "spatial.MultiPoint"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::spatial.MultiPoint
```

---

A Feature, typed, then written back:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.typed_feature({type:'Feature', id:7, geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:{name:'Québec'}})"
super -j -c "import spatial values spatial.untyped_feature(spatial.typed_feature({type:'Feature', id:7, geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:{name:'Québec'}}))"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{id:7,geometry:{coordinates:[-71.2,46.8]}::spatial.Point,properties:{name:"Québec"}}
{"type":"Feature","id":7,"geometry":{"type":"Point","coordinates":[-71.2,46.8]},"properties":{"name":"Québec"}}
```

---

A FeatureCollection, one feature without a geometry, typed and written back; then one whose point has a single
number, refused:

```mdtest-command dir=lib
super -j -c "import spatial values spatial.untyped_collection(spatial.typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:null}, {type:'Feature', geometry:null, properties:{n:2}}]}))"
super -s -c "import spatial values spatial.typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2]}, properties:null}]})"
```
```mdtest-output
{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"Point","coordinates":[-71.2,46.8]},"properties":null},{"type":"Feature","geometry":null,"properties":{"n":2}}]}
error({message:"spatial.typed: not a valid Point",on:{type:"Point",coordinates:[-71.2]}})
```

---

The kind, in both forms, of null and of a type GeoJSON does not define:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.kindof({type:'MultiPolygon', coordinates:[]}), spatial.kindof(spatial.typed({type:'LineString', coordinates:[[0,0],[1,1]]})), spatial.kindof(null), spatial.kindof({type:'Circle', coordinates:[0,0]})"
```
```mdtest-output
"MultiPolygon"
"LineString"
null
error({message:"spatial.typed: unknown geometry type",on:{type:"Circle",coordinates:[0,0]}})
```

---

The parts of a MultiPoint, in the form of the argument:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.parts({type:'MultiPoint', coordinates:[[-71.2,46.8],[-71.1,46.9]]})"
super -s -c "import spatial values spatial.parts(spatial.typed({type:'MultiPoint', coordinates:[[-71.2,46.8],[-71.1,46.9]]}))"
```
```mdtest-output
[{type:"Point",coordinates:[-71.2,46.8]},{type:"Point",coordinates:[-71.1,46.9]}]
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
[{coordinates:[-71.2,46.8]}::spatial.Point,{coordinates:[-71.1,46.9]}::spatial.Point]
```

## See also

- [Queries on Typed Geometries](../typed-geometries.md), [Types](../types.md), [Migrating to 2.0](../../migration-2.0.md)
- [spatial.geometrytype, spatial.numgeometries, spatial.geometryn](st_accessors.md): the PostGIS names, which also take either form
- [Geometries as ADM Values](../../geospatial/adm-values.md), a first reading
