# Coordinates and Reference Systems

**A position is two angles: longitude, then latitude.**  Longitude is the angle east or west of Greenwich, from
-180 to 180 degrees; latitude the angle north or south of the equator, from -90 to 90.  Québec City is at about
71.21° W, 46.81° N, written `[-71.21, 46.81]`: x is the longitude, y the latitude, in that order, as in GeoJSON
(RFC 7946).  Many web maps print the other order, "46.81, -71.21"; read that way, the point falls in Antarctica,
and nothing fails:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {right_km:round(st_distance(st_point(-71.21, 46.81), st_point(-73.57, 45.50)) / 1000),
          swapped_km:round(st_distance(st_point(46.81, -71.21), st_point(45.50, -73.57)) / 1000)}"
```
```mdtest-output
{right_km:233.,swapped_km:267.}
```

Québec City to Montréal is 233 km; with the numbers swapped, the query measures two points of Antarctica,
267 km apart.

> [!IMPORTANT]
> **Key assumption: coordinate order.**  A position is `[longitude, latitude]`, x then y, in degrees.  Nothing
> checks it: swapped numbers that stay within ±90 still make a valid position, elsewhere on Earth.  Check the
> order once, where the data comes in.

## Degrees Are Not Metres

A degree of latitude is about 111 km everywhere.  A degree of longitude shrinks toward the poles, with the
cosine of the latitude:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values 46.0, 52.0, 58.0
  | values {lat:this, one_degree_of_longitude_km:round(geo_geodesic(-72.0, this, -71.0, this) / 100) / 10,
            one_degree_of_latitude_km:round(geo_geodesic(-72.0, this, -72.0, this + 1.0) / 100) / 10}"
```
```mdtest-output
{lat:46.,one_degree_of_longitude_km:77.5,one_degree_of_latitude_km:111.2}
{lat:52.,one_degree_of_longitude_km:68.7,one_degree_of_latitude_km:111.3}
{lat:58.,one_degree_of_longitude_km:59.1,one_degree_of_latitude_km:111.4}
```

So a distance or an area computed on longitude and latitude as if they were x and y in metres is wrong, and wrong
by a different factor at each latitude.  The extension measures in metres on a model of the Earth's shape instead
(below, and next page).

## A Flat Map of a Curved Earth

The Earth is curved, but a map is flat.  Converting geographic coordinates into flat map coordinates introduces
distortions, and different projections preserve different properties.  Three ideas, one at a time:

- **The shape of the Earth.**  To compute on longitude and latitude, the Earth is modelled as an *ellipsoid*: a
  sphere slightly flattened at the poles (by about 21 km out of 6,378).  GPS uses one called **WGS 84**, and so
  does the extension.
- **Geographic and projected coordinates.**  Longitude and latitude are *geographic* coordinates: two angles on
  the ellipsoid.  A *projection* is a formula that turns them into *projected* coordinates, x and y in metres on a
  plane, the way a paper map does.
- **Every projection bends something.**  A plane cannot keep all the properties of a curved surface at once.  One
  projection keeps shapes (angles) but inflates areas toward the poles; another keeps areas or distances nearly
  right, but only within the region it was made for.

## Names for Reference Systems: EPSG Codes

A coordinate means something only in a *reference system*: geographic (which ellipsoid) or projected (which
ellipsoid, and which projection).  Each system has a number in the EPSG registry, its EPSG code.  Three matter in
this book:
- **4326**, WGS 84: longitude and latitude, the system of GPS and of GeoJSON;
- **3857**, Web Mercator: the plane of web map tiles; it keeps shapes, and its metres are true only at the equator;
- **32198**, Québec Lambert: a plane in metres made for the province; it keeps shapes, and within Québec its
  areas and distances stay within a few percent of the ground (the map below); the MTM and UTM zones are others.

> [!NOTE]
> Québec's official data uses NAD83(CSRS) (EPSG:4617), a reference system about 1.5 m from WGS 84 in Québec.  The
> extension treats the two as one.

## The Three Systems Side by Side

The same administrative regions of Québec, drawn in each system, sum up the ideas above.  What to look at: the
three circles are all 200 km in radius on the ground, so any change in their size or shape on a map is the
distortion of that map.

![Three maps of the administrative regions of Québec: longitude and latitude drawn as x and y, squashed north to south; Web Mercator, stretched to the north, where a circle of 200 km at 58° N is drawn 3.56 times too large; Québec Lambert, where the three circles of 200 km keep their size within 1.4 %. Nord-du-Québec measures 860,017 km² on the ellipsoid, 852,080 km² in Lambert and 2,776,958 km² in Web Mercator](../images/maps/projections-regions-quebec.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: generalised by the server and snapped to 500 m in Québec Lambert.</small>

Longitude and latitude drawn as x and y widen the circles more and more to the north (a degree of longitude
shrinks there, but the drawing keeps it the same width); Web Mercator keeps them round but inflates them, 3.56
times at 58° N; Québec Lambert keeps them within 1.4 %.  The areas follow: Nord-du-Québec measures 860,017 km²
on the ellipsoid, 852,080 km² on the Lambert map and 2,776,958 km² on the Mercator map.  The query and the method are on the page of
[st_transform](../super-sql/functions/st_transform.md#common-uses).

`st_transform` converts a geometry from one system to another: the place on the ground stays the same, only its
numbers change.  Both codes are its arguments:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_transform(st_point(-71.21, 46.81), 4326, 32198), st_transform(st_point(-71.21, 46.81), 4326, 3857)
  | values {x:round(st_x(this)), y:round(st_y(this))}"
```
```mdtest-output
{x:-206469.,y:316634.}
{x:-7927061.,y:5911116.}
```

The same point, in metres of Québec Lambert, then of Web Mercator.  Keep the data in longitude and latitude, and
project for a map or for a computation in a plane; some extracts of `data/` are stored in Québec Lambert, and
the queries of the book take them back with `st_transform(g, 32198, 4326)`.

## Which System Is a Geometry In?

The numbers of a position do not say which system they are in: `[-71.21, 46.81]` and `[-206469, 316634]` are
the same place, in degrees and in metres of Québec Lambert.  Something outside the numbers must say it.

> [!IMPORTANT]
> **Key assumption: coordinate reference system.**  A geometry of the extension carries no reference system, and
> `st_srid` always answers 4326.  The extension decides how to read a geometry from its numbers alone: if any
> coordinate is beyond 360 in absolute value, the geometry is taken as projected, and measured in the plane, in
> the units of its coordinates; otherwise it is taken as longitude and latitude in degrees, and measured on the
> ellipsoid.  So projected coordinates that all stay within 360 (a small local frame in metres, say) are read as
> degrees, without an error.  Keep data in longitude and latitude, or in a projection whose coordinates are
> large, and say in your own code which system a layer is in.

Two points 100 m apart, in a small local frame and in Québec Lambert:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {local_frame_km:round(st_distance(st_point(0., 0.), st_point(100., 0.)) / 1000),
          lambert_m:st_distance(st_point(-206469., 316634.), st_point(-206369., 316634.))}"
```
```mdtest-output
{local_frame_km:11132.,lambert_m:100.}
```

The local frame comes out 11,132 km long, read as 100 degrees of longitude along the equator; Québec Lambert,
whose coordinates are beyond 360, comes out right.

`st_transform` trusts its first code in the same way: a point in degrees given as `st_transform(g, 32198, 4326)`
is read as a few metres from the origin of Québec Lambert, and comes back near 44° N, 68.5° W, off the coast of
Maine, without an error.  `st_setsrid` changes nothing: it returns its input as is, so it can neither declare
nor convert a system.

See also: [st_transform](../super-sql/functions/st_transform.md) and its supported codes; position, SRID,
datum and projection in the [Glossary](../glossary.md#reference-systems-and-units).

Next: [Measuring on a Curved Earth](measuring.md).
