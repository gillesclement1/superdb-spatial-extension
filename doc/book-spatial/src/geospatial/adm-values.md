# Geometries as ADM Values

**A geometry is an ordinary SuperDB value whose type says its kind.**  The engine has no geometry column and no
native geometry type.  A geometry has two forms: a [GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946)
record, whose `type` field names the kind, as it comes from a file; or the same coordinates in a value of a named
type, `Point` to `GeometryCollection`, that the library declares in SuperSQL (`geo-types.spq`): the typed form.
`geo_typed` gives the typed form; its type is the kind:

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed({type:'Polygon', coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}) | values {kind:nameof(this), type:typeof(this)}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{kind:"Polygon",type:<Polygon>}
```

The kinds, in words first:
- a **Point** is one position, `[longitude, latitude]`;
- a **LineString** is an array of positions, joined in order by straight edges;
- a **Polygon** is an area.  Its outline is a *ring*: a line that closes on itself, its last position repeating
  the first (the triangle above has three corners and four positions).  The first ring is the outer boundary, the
  *shell*; any further rings are *holes*, areas cut out of it, such as an enclave inside a municipality;
- a **MultiPoint**, **MultiLineString** or **MultiPolygon** is one feature made of several parts: a municipality
  with islands is one MultiPolygon, not several rows.

The depth of the arrays follows from the kind:

![Four small maps, each beside the start of its typed SUP value: a school as a Point, one position [-71.2454,46.8132] with x the longitude and y the latitude; the Rivière Saint-Charles as a LineString of 45 positions; Saint-Aimé as a Polygon whose second ring is a hole, an enclave; Côte-Saint-Luc as a MultiPolygon of three parts](../images/maps/geometry-types.svg)

<small>Data: Localisation des établissements d'enseignement du réseau scolaire au Québec, Ministère de l'Éducation and Ministère de l'Enseignement supérieur (Government of Québec), via Données Québec, CC BY 4.0, location only; Géobase du réseau hydrographique du Québec (GRHQ) and Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0; Limites administratives de l'agglomération de Montréal, Ville de Montréal open data, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

What follows for a SuperDB developer:
- a layer is a table of records with a `geometry` field beside the others (`{fid, name, geometry}`): no wrapper,
  no special column, and the usual operators (`where`, `join`, `aggregate`, `sort`) apply.  A GeoJSON file
  wraps each record in a *Feature*, `{type:"Feature", properties:{…}, geometry:{…}}`, and often all of them in a
  *FeatureCollection*; `values {...properties, geometry}` turns a Feature into a row of a layer (see
  [File Formats](../super-sql/preparer/formats.md));
- the type checker knows the kinds of a typed column, the union of those it holds, and refuses a field that only
  some kinds have; `geo_kind`, `geo_coords` and `geo_parts` read any kind in either form;
- every function of the extension takes either form, and gives a geometry it computes from its argument in the
  form of that argument; `geo_untyped` writes GeoJSON back for output;
- a typed polygon takes about half the memory of its GeoJSON form, its coordinates `float64` throughout.

## What Makes a Polygon Valid

The measures and the tests assume a *valid* polygon: every ring closed, no edge crossing another, holes inside
the shell and apart from each other.  A polygon that breaks these rules is not refused; it gives a wrong number.
A ring drawn as a bow tie, its two edges crossing in the middle, has an area of 0:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {square_km2:round(st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}) / 1e4) / 100,
          bow_tie_km2:round(st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.9],[-71.2,46.8],[-71.3,46.9],[-71.3,46.8]]]}) / 1e4) / 100}"
```
```mdtest-output
{square_km2:84.79,bow_tie_km2:0.}
```

The same four corners, visited in another order: the two triangles of the bow tie turn in opposite directions,
and their areas cancel.

> [!IMPORTANT]
> **Key assumption: geometry validity.**  The measures and the tests do not check validity.  A self-intersecting ring, or a
> ring that is not closed, gives no error and can give a wrong area, length or answer.  Check a layer once, when
> it comes in, with [geo_validate](../super-sql/operators/geo_validate.md), which names the rule each polygon
> breaks; [geo_makevalid](../super-sql/multi-step/geo_makevalid.md) repairs them.

## Further Reading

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
