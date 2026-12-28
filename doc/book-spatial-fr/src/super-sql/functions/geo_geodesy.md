# Géodésie {#geodesy}

*Fonctions*

La distance géodésique entre deux points, et la superficie sous une arête, sur l'ellipsoïde WGS 84

## Synopsis {#synopsis}

```
geo_geodesic(lon1, lat1, lon2, lat2 float64) -> float64
geo_edge_area(lon1, lat1, lon2, lat2 float64) -> float64
geo_edge_area_short(lon1, lat1, lon2, lat2 float64) -> float64
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalents PostGIS : `ST_Distance(geog, geog)` pour deux points ;
pour la superficie sous une arête, le calcul interne de `ST_Area(geog)`.

## Description {#description}

**Choix de la fonction.** `geo_geodesic` renvoie, en mètres, la distance entre deux points fournis sous forme de simples
nombres, sans qu'il soit nécessaire de construire une géométrie. Elle renvoie la même distance que
[st_distance](st_measures.md#st_distance) entre deux points. `geo_edge_area` et `geo_edge_area_short` sont les
composants internes de [st_area](st_measures.md#st_area) et de l'opérateur [geo_area](../operators/geo_area.md) ; leur
appel direct ne se justifie que pour calculer une superficie arête par arête. Pour la distance entre chaque point d'une
couche et les polygones d'une autre, employez les opérateurs [geo_edge_rows, geo_near_boxes,
geo_point_distance](../operators/geo_measures.md).

**Méthode de calcul.** <a id="geo_geodesic"></a>`geo_geodesic` calcule la distance géodésique sur l'ellipsoïde WGS 84
par la formule inverse de Vincenty, en dix itérations déroulées. Sur 20 000 paires distantes de 0,1 mm à 2 833 km, son
écart maximal avec GeographicLib est de 10 µm. La convergence se dégrade pour des points presque antipodaux (distants
d'environ 20 000 km).

<a id="geo_edge_area"></a>`geo_edge_area` renvoie, en m², la superficie comprise entre l'équateur et la géodésique qui
va de (lon1 ; lat1) à (lon2 ; lat2) : c'est le S12 de Karney, comme dans GeographicLib. La superficie d'un anneau
est la valeur absolue de la somme des S12 de ses arêtes.

<a id="geo_edge_area_short"></a>`geo_edge_area_short` effectue le même calcul sur la sphère authalique (de même
superficie que l'ellipsoïde), avec un arc de grand cercle au lieu de la géodésique. Il ne requiert qu'un seul appel à
`atan2` et s'écarte de moins de 0,1 m² du résultat ellipsoïdal sur les arêtes de moins de 0,01° ; c'est pourquoi
`geo_area` l'emploie pour ces arêtes.

## Exemples {#examples}

---

La distance, en mètres, entre deux points éloignés d'environ 230 km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "values geo_geodesic(-71.2080, 46.8139, -73.5673, 45.5017)"
```
```mdtest-output
233402.2463010439
```

---

La superficie d'un carré de 0,1° de côté, calculée de deux façons à partir des S12 de ses arêtes :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values [[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]
  | values {r:this, i:[0,1,2,3]}
  | unnest i:=i with r
  | values {long:geo_edge_area(r[i][0], r[i][1], r[i+1][0], r[i+1][1]), short:geo_edge_area_short(r[i][0], r[i][1], r[i+1][0], r[i+1][1])}
  | aggregate l:=sum(long), s:=sum(short)
  | values {long:abs(l), short:abs(s)}"
```
```mdtest-output
{long:8.478617970122528e+07,short:8.478617981434631e+07}
```

```mdtest-input points.json
{"id":1,"kind":"school","lon":-71.30,"lat":46.835}
{"id":2,"kind":"school","lon":-71.28,"lat":46.85}
{"id":3,"kind":"contaminated site","lon":-71.2905,"lat":46.8305}
{"id":4,"kind":"contaminated site","lon":-71.26,"lat":46.835}
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**À quelle distance de l'hôtel du Parlement du Québec chaque point se trouve-t-il ?** `geo_geodesic` accepte
de simples coordonnées, sans qu'il soit nécessaire de construire une géométrie :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "from '$HOME/points.json' | values {id, kind, km:round(geo_geodesic(-71.2141, 46.8087, lon, lat)::float64 / 10) / 100} | sort km"
```
```mdtest-output
{id:4,kind:"contaminated site",km:4.56}
{id:3,kind:"contaminated site",km:6.31}
{id:2,kind:"school",km:6.81}
{id:1,kind:"school",km:7.18}
```

---

**La superficie d'un lac à partir de son anneau** : `geo_edge_area` est appliquée à chaque arête (l'anneau du lac
Beauport, représenté par un carré de 0,01° de côté), puis le calcul est repris sur la sphère authalique avec
`geo_edge_area_short` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values {e:geo_edge_area(-71.30, 46.96, -71.29, 46.96)::float64 + geo_edge_area(-71.29, 46.96, -71.29, 46.97)::float64
           + geo_edge_area(-71.29, 46.97, -71.30, 46.97)::float64 + geo_edge_area(-71.30, 46.97, -71.30, 46.96)::float64,
          s:geo_edge_area_short(-71.30, 46.96, -71.29, 46.96)::float64 + geo_edge_area_short(-71.29, 46.96, -71.29, 46.97)::float64
           + geo_edge_area_short(-71.29, 46.97, -71.30, 46.97)::float64 + geo_edge_area_short(-71.30, 46.97, -71.30, 46.96)::float64}
  | values {ha:round(abs(e) / 100) / 100, diff_m2:round(abs(abs(e) - abs(s)) * 100) / 100}"
```
```mdtest-output
{ha:84.61,diff_m2:0.}
```

Les conversions `::float64` indiquent au vérificateur de types que les résultats sont des nombres, avant leur
addition ou leur division. Sur des arêtes aussi courtes, la sphère donne la même superficie à une fraction de
mètre carré près ; c'est pourquoi [geo_area](../operators/geo_area.md) l'emploie pour elles.

---

*La carte de cet exemple, et la façon de la lire, se trouvent dans [Mesurer sur une Terre
courbe](../../geospatial/measuring.md).*

**La géodésique et la ligne droite sur deux cartes.** Du centre de Montréal à celui de la Côte-Nord, cet exemple
compare la distance géodésique, la distance sur la sphère, le cap et la longueur du segment droit tracé sur une carte
en projection de Lambert, puis sur une carte Web Mercator. Sur l'extrait de `data/` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '../../../../data/sda/regions.jsonl'
  | values {g:st_transform(geometry, 32198, 4326), c:st_transform(st_centroid(geometry), 32198, 4326)}
  | where st_contains(g, st_point(-73.57, 45.50)) or st_contains(g, st_point(-66.38, 50.21))
  | sort st_y(c) | aggregate p:=collect(c) | values {a:p[0], b:p[1]}
  | values {ellipsoid_km:round(st_distance(a, b)) / 1000, sphere_km:round(st_distancesphere(a, b)) / 1000,
            geodesic_km:round(geo_geodesic(st_x(a), st_y(a), st_x(b), st_y(b))) / 1000,
            heading:round(st_azimuth(a, b) * 180 / pi()),
            lambert_map_km:round(st_distance(st_transform(a, 4326, 32198), st_transform(b, 4326, 32198))) / 1000,
            mercator_map_km:round(st_distance(st_transform(a, 4326, 3857), st_transform(b, 4326, 3857))) / 1000}"
```
```mdtest-output
{ellipsoid_km:904.409,sphere_km:903.015,geodesic_km:904.409,heading:43.,lambert_map_km:901.036,mercator_map_km:1362.758}
```

Chaque région est celle qui contient un point connu (Montréal, Sept-Îles) ; son centre est le centroïde de son contour
dans la conique conforme de Lambert du Québec. `st_distance` entre deux points et `geo_geodesic` donnent la même
distance géodésique ; la sphère de `st_distancesphere` donne ici une distance inférieure de 1,4 km. Sur la carte,
`st_project` trace la géodésique à partir de Montréal, dans la direction que donne `st_azimuth`, tous les 9 km. Le
script [`scripts/maps/geodesic-regions.sh`](../../scripts/maps/geodesic-regions.sh) dessine la carte
(`sh doc/book-spatial/src/scripts/maps/geodesic-regions.sh data map.svg` à la racine du dépôt).

## Voir aussi {#see-also}

- [geo_area](../operators/geo_area.md), [st_distance, st_area](st_measures.md), [distance aux polygones](../operators/geo_measures.md)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
