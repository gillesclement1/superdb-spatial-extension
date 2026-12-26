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
267 km apart.  Check the order once, where the data comes in.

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
by a different factor at each latitude.  The extension measures in metres on the ellipsoid instead (next page).

## Reference Systems and EPSG Codes

Coordinates mean something only in a reference system, which an EPSG code names:
- **4326**, WGS 84: longitude and latitude, the system of GPS and of GeoJSON.  NAD83(CSRS), the system of Québec's
  official data (4617), is about 1.5 m from it; the extension treats them as one;
- **3857**, Web Mercator: the plane of web map tiles, in metres that are not ground metres;
- **32198**, Québec Lambert: a plane in metres made for the province; the MTM and UTM zones are others.

A plane is a *projection* of the ellipsoid, and every projection bends something: shapes, areas or distances.  The
same regions of Québec, three ways:

![Three maps of the administrative regions of Québec: longitude and latitude drawn as x and y, squashed north to south; Web Mercator, stretched to the north, where a circle of 200 km at 58° N is drawn 3.56 times too large; Québec Lambert, where the three circles of 200 km keep their size within 1.4 %. Nord-du-Québec measures 860,017 km² on the ellipsoid, 852,080 km² in Lambert and 2,776,958 km² in Web Mercator](../images/maps/projections-regions-quebec.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: generalised by the server and snapped to 500 m in Québec Lambert.</small>

The three circles are 200 km in radius on the ground.  Longitude and latitude drawn as x and y widen them more and
more to the north; Web Mercator keeps them round but inflates them, 3.56 times at 58° N; Québec Lambert keeps
them within 1.4 %.  The query and the method are on the page of
[st_transform](../super-sql/functions/st_transform.md#common-uses).

A value of the extension carries no reference system: a geometry is in longitude and latitude (4326) unless the
query says otherwise, and both codes are arguments of `st_transform`:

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

See also: [st_transform](../super-sql/functions/st_transform.md) and its supported codes; position, SRID,
datum and projection in the [Glossary](../glossary.md#reference-systems-and-units).

Next: [Measuring on a Curved Earth](measuring.md).
