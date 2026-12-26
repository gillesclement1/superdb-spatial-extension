# Geometries as ADM Values

**A geometry is an ordinary SuperDB value whose type says its kind.**  The extension adds no geometry column and
no native type: a geometry is a [GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946) record, or the same
coordinates in a value of a named type, `Point` to `GeometryCollection` (the typed form).  `geo_typed` gives the
typed form; its type is the kind:

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed({type:'Polygon', coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}) | values {kind:nameof(this), type:typeof(this)}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{kind:"Polygon",type:<Polygon>}
```

A position is `[longitude, latitude]`; a LineString an array of positions; a Polygon an array of rings, the shell
first, then the holes; a MultiPolygon an array of polygons.  The depth of the arrays follows from the kind:

![Four small maps, each beside the start of its typed SUP value: a school as a Point, one position [-71.2454,46.8132] with x the longitude and y the latitude; the Rivière Saint-Charles as a LineString of 45 positions; Saint-Aimé as a Polygon whose second ring is a hole, an enclave; Côte-Saint-Luc as a MultiPolygon of three parts](../images/maps/geometry-types.svg)

<small>Data: Localisation des établissements d'enseignement du réseau scolaire au Québec, Ministère de l'Éducation and Ministère de l'Enseignement supérieur (Government of Québec), via Données Québec, CC BY 4.0, location only; Géobase du réseau hydrographique du Québec (GRHQ) and Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0; Limites administratives de l'agglomération de Montréal, Ville de Montréal open data, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

What follows for a SuperDB developer:
- a layer is a table of records with a `geometry` field beside the others (`{fid, name, geometry}`): no wrapper,
  no special column, and the usual operators (`where`, `join`, `aggregate`, `sort`) apply;
- the type checker knows the kinds of a typed column, the union of those it holds, and refuses a field that only
  some kinds have; `geo_kind`, `geo_coords` and `geo_parts` read any kind in either form;
- every function of the extension takes either form, and gives a geometry it computes from its argument in the
  form of that argument; `geo_untyped` writes GeoJSON back for output;
- a typed polygon takes about half the memory of its GeoJSON form, its coordinates `float64` throughout.

Why the algebraic data model makes this work, and what it replaces in a spatial database, is the subject of
[Spatial Data in the Algebraic Data Model](../adm.md).  The types used in the synopses are on the page
[Types](../super-sql/types.md); the typed form, its type checker and Parquet in
[Queries on Typed Geometries](../super-sql/typed-geometries.md); its functions in
[Typed and GeoJSON Forms](../super-sql/functions/geo_types.md); the accessors that read a geometry's parts in
[Accessors](../super-sql/functions/st_accessors.md#the-kinds-of-geometry-typed).

Next, two pages to come:
- relations, a point in a polygon and polygons that meet: until then,
  [Where Are You?](../getting-started/where-are-you.md);
- boxes and indexes, filter by box then refine: until then,
  [Spatial Indexing the ADM Way](../spatial-indexing.md) and the map of
  [the bounding box functions](../super-sql/functions/st_bbox.md#filter-by-box-then-refine).
