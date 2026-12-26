# Case Study: Schools and Flood Zones

**The question.**  Around Maniwaki, in the MRC de La Vallée-de-la-Gatineau, which schools lie in a flood zone, or
close to one?  The answer uses three layers of Quebec open data, published on Données Québec, and the ideas of the
previous pages one after the other: layers as rows, a join on a relation instead of a key, a distance in metres,
an area on the ellipsoid.  The extracts are in the repository's `data/` directory; the queries below run on them
as they are.

## The Three Layers

- **Municipalities**: the municipal boundaries of the *Découpages administratifs* (SDA), one row per municipality,
  `{fid, code, name, mrc, geometry}`;
- **Schools**: the *Localisation des établissements d'enseignement*, one row per school and level of teaching,
  `{lon, lat, level}`: a position given as two numbers, not yet a geometry;
- **Flood zones**: the *Base de données des zones à risque d'inondation* (BDZI), one row per kind of zone, `0-20
  years` (flooded on average once in 20 years or more often) and `20-100 years` (less often, but at least once in 100
  years on average), each a MultiPolygon.

The flood zones, their kind of geometry and their area:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {zone, kind:geo_kind(geometry), km2:round(st_area(geometry) / 1e4) / 100}" ../../../../data/bdzi/maniwaki.jsonl
```
```mdtest-output
{zone:"0-20 years",kind:"MultiPolygon",km2:5.97}
{zone:"20-100 years",kind:"MultiPolygon",km2:2.82}
```

The area is in square metres on the ellipsoid, divided by 1e6 for km² ([Understanding Distances, Areas and
Units](units.md)).  The extract is generalised (see [Data Quality](quality.md#fidelity-and-level-of-detail)): it
is not the official regulatory map, and the areas are those of the drawing.

## Which Municipality Holds Each School?

The schools carry no municipality code; the link is their position.  A join whose condition is a relation,
`st_contains(municipality, school)` ([Boxes, Indexes and Spatial Joins](boxes.md)):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '../../../../data/meq/maniwaki.jsonl'
  | join (from '../../../../data/sda/maniwaki.jsonl') as {school, m}
      on st_contains(m.geometry, st_point(school.lon, school.lat))
  | aggregate schools:=count() by municipality:=m.name
  | sort -r schools, municipality"
```
```mdtest-output
{municipality:"Maniwaki",schools:13}
{municipality:"Sainte-Thérèse-de-la-Gatineau",schools:1}
{municipality:"Déléage",schools:1}
```

Fifteen rows, each in one municipality.  With 15 points and 11 polygons, a nested loop is fine; for a layer of
thousands of points, prepare the municipalities and use [geo_locate](../super-sql/operators/geo_locate.md)
([Joining on a Spatial Predicate](../joins.md)).

## Which Schools Lie in a Flood Zone, or Near One?

Two relations at once: in a zone (`st_contains`), or within 100 m of one (`st_dwithin`, metres on the ellipsoid).
Every school is tested against both zones, and a school counts once: by its position and level, as on the map
below (several programmes of one level can share a building):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '../../../../data/meq/maniwaki.jsonl'
  | join (from '../../../../data/bdzi/maniwaki.jsonl') as {school, zone} on true
  | aggregate inside:=or(st_contains(zone.geometry, st_point(school.lon, school.lat))),
              near:=or(st_dwithin(zone.geometry, st_point(school.lon, school.lat), 100.0))
      by lon:=school.lon, lat:=school.lat, level:=school.level
  | aggregate schools:=count() by class:=inside ? '1. in a flood zone' : near ? '2. within 100 m of one' : '3. farther'
  | sort class"
```
```mdtest-output
{class:"1. in a flood zone",schools:5}
{class:"2. within 100 m of one",schools:3}
{class:"3. farther",schools:6}
```

![Map of Maniwaki: the flood zones of the BDZI (0–20 and 20–100 years) along the Gatineau and the Désert, and the schools of the MRC de La Vallée-de-la-Gatineau: 5 inside a zone, 3 within 100 m of one, 5 farther](../images/maps/flood-schools-maniwaki.svg)

<small>Data: Base de données des zones à risque d'inondation (BDZI), Ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified. Not the official regulatory flood map; not endorsed by the Government of Québec.</small><br>
<small>Data: Localisation des établissements d'enseignement du réseau scolaire au Québec, Ministère de l'Éducation and Ministère de l'Enseignement supérieur (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: location and type only.</small><br>
<small>Boundaries: Découpages administratifs (SDA); hydrography: Géobase du réseau hydrographique du Québec (GRHQ); Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

What to look at: the map shows the 13 schools of its frame; the query counts the 14 of the extract.  A school "in"
a zone is a point in a polygon: the position of the school, not its building or its yard.  A school on the very
edge of a zone would be *covered* but not *contained* ([Relations](relations.md)): `st_covers` would count it in.

## What the Answer Says, and What It Does Not

- It says where the schools are against the drawn zones, at the precision of the extract.
- It does not say that a school will be flooded: the zones are probabilities of flooding, the drawing is
  generalised, and a building's floor may be above the water.
- The threshold of 100 m is a choice; a different one gives different counts.  Say which one a result used.

## Going Further

- The area of each municipality in a flood zone: [geo_intersection_area](../super-sql/operators/geo_intersection_area.md).
- A band of 100 m around the zones, as a polygon to draw or to measure: [geo_buffer](../super-sql/multi-step/geo_buffer.md).
- The script that draws the map from the same extracts: `scripts/maps/flood-schools.sh`.

Next: the [SuperSQL Extension](../super-sql/intro.md), or the [Function Reference](../super-sql/functions/intro.md).
