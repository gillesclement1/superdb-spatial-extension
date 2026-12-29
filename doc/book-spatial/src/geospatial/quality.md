# Data Quality

**The problem.**  A layer loads without error, the queries run, and an area comes out as zero, or a point falls in
no municipality.  A data engineer checks types, nulls and duplicates; spatial data adds checks of its own, because
a geometry can be well formed as JSON and still not describe a shape that the functions can measure.  This page
separates the three things "correct" can mean for a geometry, and names the tools for each.

## Three Levels of Correct

| Level | The question | Who answers |
|---|---|---|
| **structure** | is it a geometry at all: a known kind, coordinates nested at the right depth? | `spatial.typed`, when a layer is typed |
| **validity** | does it describe a proper shape: closed rings, no edge that crosses another, holes inside their shell? | [spatial.validate](../super-sql/operators/geo_validate.md), which gives the reason |
| **fidelity** | does it match the ground: the right place, at the right level of detail? | no function: the source's documentation, and a look at a map |

The first level is a matter of types, as for any data.  `spatial.typed` refuses what is not a geometry, and accepts
what is a geometry but not a valid one:

```mdtest-command dir=lib
super -s -c "import spatial
  values {name:'closed square', g:{type:'Polygon', coordinates:[[[0.,0.],[1.,0.],[1.,1.],[0.,1.],[0.,0.]]]}},
         {name:'ring not closed', g:{type:'Polygon', coordinates:[[[0.,0.],[1.,0.],[1.,1.],[0.,1.]]]}},
         {name:'bow tie', g:{type:'Polygon', coordinates:[[[0.,0.],[1.,1.],[1.,0.],[0.,1.],[0.,0.]]]}},
         {name:'brackets missing', g:{type:'Polygon', coordinates:[[0.,0.],[1.,0.],[1.,1.],[0.,1.],[0.,0.]]}},
         {name:'unknown kind', g:{type:'Circle', coordinates:[0.,0.]}}
  | values {name, structure:is_error(spatial.typed(g)) ? 'refused' : 'accepted'}"
```
```mdtest-output
{name:"closed square",structure:"accepted"}
{name:"ring not closed",structure:"accepted"}
{name:"bow tie",structure:"accepted"}
{name:"brackets missing",structure:"refused"}
{name:"unknown kind",structure:"refused"}
```

The ring that is not closed and the bow tie pass the type check: they are the next level's business.  As in
PostGIS, the readers of WKT and WKB are stricter than GeoJSON on one rule: `spatial.geomfromtext` and `spatial.geomfromwkb`
refuse a ring that is not closed or has fewer than four positions, with an error that names the function.

## Validity

The rules of a valid polygon are those of the [previous pages](adm-values.md#what-makes-a-polygon-valid): each ring
closed, with at least four positions, no edge that crosses another, every hole inside its shell.  The measures and
the tests do not check them, for speed: on a bow tie, `spatial.area` returns 0 without an error, and on a ring that is
not closed, the result is unreliable.  The constructors check the ring they build (`spatial.polygon` and
`spatial.makepolygon` refuse a line that is not closed), and so do the readers of WKT and WKB, but a polygon read from
GeoJSON is taken as it is.  Check a layer once, when it comes in, rather than every query:
- [spatial.validate](../super-sql/operators/geo_validate.md) checks every polygon of a layer and gives the reason of the
  first rule broken (`Ring is not closed`, `Self-intersection`, `Hole lies outside shell`…), as PostGIS's
  `ST_IsValidReason` does;
- [geo_makevalid](../super-sql/multi-step/geo_makevalid.md) repairs the invalid ones, as PostGIS's `ST_MakeValid`
  does: a bow tie becomes two triangles.  A repair changes the data: keep the reason, and look at what changed.

## Fidelity and Level of Detail

A boundary in a file is a drawing of the boundary on the ground, made at some scale and some date.  Open data
layers are often *generalised*: their boundaries are drawn with fewer vertices than the survey, so that they load
and draw fast.  The maps of this book say so in their credits ("generalised by the server").  A measure on a
generalised layer is a measure of the drawing: a perimeter shrinks as vertices are removed, and a point near a
boundary can change side.  No function can tell how far a drawing is from the ground; the source's documentation
says at what scale it was made.

Simplifying a layer yourself is the same operation, under control.  The Douglas-Peucker algorithm drops each vertex
that lies closer than a *tolerance* to the line through its neighbours.  Applied polygon by polygon, it simplifies
each shared boundary twice, differently, and opens gaps and overlaps between neighbours.
[geo_simplify](../super-sql/operators/geo_simplify.md) simplifies a layer as a *coverage*: each shared boundary
once, so that it stays shared.

![Three maps of the 73 municipalities of the lower Richelieu valley: the input, 5,839 vertices; simplified polygon by polygon at 500 m, where 265 segments of shared boundaries, in red, no longer match the neighbour's and open gaps and overlaps; simplified by geo_simplify at 500 m, 1,577 vertices, where every shared boundary stays shared](../images/maps/simplify-richelieu.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: geometry, code and name only; generalised by the server and snapped to 1e-5°.</small>

What to look at: in the middle map, the red segments are where two neighbours no longer agree.  A tolerance has a
unit: `geo_simplify` takes it in degrees, or in metres when asked, and a degree of longitude is not a degree of
latitude (see [Understanding Distances, Areas and Units](units.md)).

## Precision of the Computations

The exact tests of the extension work on integers, the coordinates rounded to a grid of 1e-7 degree, about 1 cm.
Two positions closer than that are the same position; a point within a centimetre of a boundary is on it.  That is
far below the accuracy of most open data, whose boundaries are often drawn to the metre or coarser.  The grid is in
degrees: the operators that prepare a layer (`spatial.prepare` and its kin) refuse a polygon or a line in projected
coordinates, with an error that names it, rather than give a wrong answer; convert it with
[spatial.transform](../super-sql/functions/st_transform.md) first.  The
precision of the coordinates, the exactness of the tests and the accuracy of the measures are set side by side in
[Precision](../super-sql/types.md#precision).

See also: [What Makes a Polygon Valid](adm-values.md#what-makes-a-polygon-valid),
[Queries on Typed Geometries](../super-sql/typed-geometries.md) (errors kept as values, never a lost row),
[Errors](../super-sql/types.md#errors).

Next: [Case Study: Schools and Flood Zones](case-study.md).
