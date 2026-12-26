# Spatial Indexing the ADM Way

"Which features are in this box?" is the first step of most spatial queries: the filter before the exact test
(see [Boxes, Indexes and Spatial Joins](geospatial/boxes.md)).  On a large layer, the query should not even read
the features that lie far from the box.  The extension answers in the way of the
[algebraic data model](adm.md): no structure beside the data, only values that any query can read.  Three ordinary
pieces, put together, do the work of a coarse spatial index:

1. **the bounding box stored in each geometry**, the member `bbox` of GeoJSON;
2. **a layer sorted by a spatial key**, so that features near each other on the ground are near each other in the
   file;
3. **the zone maps of the storage**, which let a filter skip the parts of a file that cannot match.

The first piece is delivered (with the experimental engine, see [Installation](getting-started/install.md)).  The
second can be done by hand today.  The third works on fields of a record, not yet on the elements of an array: this
page says what each piece gives now, and what is left to do.

> [!NOTE]
> **For PostGIS users.**  PostGIS answers the same question with a GiST index: an R-tree of boxes, kept beside the
> table and updated with it, that the planner walks before it reads a row.  Here there is nothing beside the table:
> the boxes are in the values, the order is that of the file, and the ranges are kept by the storage.  The nearest
> PostGIS notion to the zone maps below is a BRIN index on a table clustered by a spatial key.

## The Stored Bounding Box

RFC 7946 (section 5) lets a GeoJSON geometry carry its box, `[west, south, east, north]`; the named types of the
extension have the same field (`bbox?:BBox`, with `type BBox = [float64]`).  [st_addbbox](super-sql/functions/st_bbox.md#st_addbbox)
computes it once, when a layer is loaded, and the predicates read it: a point outside the box of a polygon is
answered without walking the rings (see [The Stored Bounding Box](super-sql/functions/st_bbox.md#the-stored-bounding-box)
for the list of functions).  A point gets no box: it is its own box.

The box is data like any other: a query can read it, filter on it, or write it out.  Here, the watercourses of a
layer (simplified lines, for the example) whose box meets a box around Québec City:

```mdtest-input rivers.json
{"rid":1,"name":"River A","g":{"type":"LineString","coordinates":[[-71.40,46.70],[-71.30,46.78],[-71.21,46.82]]}}
{"rid":2,"name":"River B","g":{"type":"LineString","coordinates":[[-73.70,45.45],[-73.60,45.50],[-73.52,45.56]]}}
{"rid":3,"name":"River C","g":{"type":"LineString","coordinates":[[-71.25,46.88],[-71.15,46.95]]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -o $HOME/rivers.bsup -c "
  from '$HOME/rivers.json' | values {rid, name, g:st_addbbox(g)}" &&
super -s -c "
  from '$HOME/rivers.bsup'
  | where g.bbox[0] <= -71.1 and g.bbox[2] >= -71.3 and g.bbox[1] <= 46.9 and g.bbox[3] >= 46.7
  | values {rid, name, bbox:g.bbox}"
```
```mdtest-output
{rid:1,name:"River A",bbox:[-71.4,46.7,-71.21,46.82]}
{rid:3,name:"River C",bbox:[-71.25,46.88,-71.15,46.95]}
```

The second query needs no library: the box is a field.  The boxes that meet are candidates, not answers; the exact
test comes after, on the candidates only.  This filter does not handle a box across the antimeridian (west greater
than east), which the predicates of the library do.

## A Layer Sorted by a Spatial Key

A space-filling curve gives each position a number such that positions near each other on the ground mostly get
numbers near each other.  The Z-order curve (Morton's key) interleaves the bits of the longitude and the latitude;
the Hilbert curve does the same with fewer jumps, at a higher cost to compute.  Sorted by such a key, a layer is
stored region by region instead of in the order of its source.

A geohash is a Z-order key written in base 32, and [st_geohash](super-sql/functions/st_formats.md#st_geohash) computes it.  The
schools of a layer (names and positions made up for the example), sorted by it, come out grouped by city:

```mdtest-input schools.json
{"sid":1,"name":"School 1","lon":-71.2210,"lat":46.8120}
{"sid":2,"name":"School 2","lon":-73.5670,"lat":45.5080}
{"sid":3,"name":"School 3","lon":-71.2150,"lat":46.8060}
{"sid":4,"name":"School 4","lon":-73.5810,"lat":45.5220}
{"sid":5,"name":"School 5","lon":-71.2420,"lat":46.8200}
{"sid":6,"name":"School 6","lon":-73.6010,"lat":45.5150}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '$HOME/schools.json' | sort st_geohash(st_point(lon, lat)) | values {sid, lon, lat}"
```
```mdtest-output
{sid:6,lon:-73.601,lat:45.515}
{sid:2,lon:-73.567,lat:45.508}
{sid:4,lon:-73.581,lat:45.522}
{sid:5,lon:-71.242,lat:46.82}
{sid:3,lon:-71.215,lat:46.806}
{sid:1,lon:-71.221,lat:46.812}
```

The three schools of Montréal come first, then the three of Québec City.  On a whole layer, a box around one city
then falls on a few consecutive parts of the file.

## Zone Maps

A BSUP file is written in frames.  SuperDB keeps, for each frame, the least and the greatest value of each field (a
*zone map*), and a `where` that compares a field with constants skips the frames whose range cannot match, without
decoding them; the experimental engine also prunes when the comparison is written inside a user function.  The skipped frames are not read; the answer is the same.

On a sorted layer, the ranges of the frames are narrow, and a box query skips most of them.  Measured on
300 000 points `{pid, lon, lat}` and a box around Montréal:

| Layer | Frames read |
|---|---:|
| in the order of its source | 30 of 30 |
| sorted by a Morton key (16 bits of longitude and 16 of latitude) | 2 of 30 (17 skipped by the zone maps) |

The same holds for a box around Québec City.  That is the whole index: the bounding boxes are in the values, the
order is that of the file, and the ranges are kept by the storage.  There is nothing to build, to update or to
keep in step with the table.

## What Is Not There Yet

- **Zone maps do not look inside arrays.**  They keep the range of a field, not of the elements of an array: a
  filter on `g.bbox[0]` to `g.bbox[3]` gives the right answer but reads every frame.  The measure above is on points
  whose longitude and latitude are fields of the record; for lines and polygons, the boxes are in the array `bbox`,
  and the frames are not skipped.  Teaching the zone maps the elements of an array, in a general way (their format
  and the pruning), is the next step.
- **Layers are not sorted at load.**  The extension has no operator that computes a Morton or Hilbert key, or that
  sorts a layer by one; a layer stays in the order it was written, unless the query that writes it sorts it (with
  `st_geohash`, as above).
- **A coarse index, not a join.**  The zone maps help a query that filters one layer by a fixed box.  To relate two
  layers (every point against every polygon), the prepared datasets of [geo_prepare](super-sql/operators/geo_prepare.md)
  and the joins on equal keys remain the way (see [Joining on a Spatial Predicate](joins.md)).
- **The box is trusted.**  A box that does not hold its geometry gives wrong answers, in the predicates as in a
  filter on the box (see [The Box Is Trusted](super-sql/functions/st_bbox.md#the-box-is-trusted)).

The measures of the stored box are in [Benchmarks](benchmarks.md#bbox).
