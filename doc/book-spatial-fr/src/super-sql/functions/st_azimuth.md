# spatial.azimuth, spatial.project {#spatialazimuth-spatialproject}

*Fonctions*

Directions et destinations sur l'ellipsoïde WGS 84

| En un coup d'œil | |
|---|---|
| Entrée | deux Points (`spatial.azimuth`) ; un Point, une distance et un azimut (`spatial.project`) |
| Sortie | `spatial.azimuth` : float64 ; `spatial.project` : un Point |
| Unités | angles en radians, dans le sens horaire à partir du nord, dans [0, 2π) ; distances en mètres sur l'ellipsoïde ; coordonnées projetées : les unités de la projection, angles dans le sens horaire à partir de l'axe des y |
| Cas limites | `spatial.azimuth` d'un point et de lui-même : null |
| Limites | les points presque antipodaux (distants d'environ 20 000 km) sont moins exacts (3e-4 degré) |
| Voir aussi | [spatial.rotate](st_affine.md), dont les angles se mesurent dans le sens antihoraire ; [Comprendre les distances, les superficies et les unités](../../geospatial/units.md) |

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le dossier `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent en minuscules seulement
(`spatial.area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont sensibles à la casse en SuperSQL.

Les deux fonctions résolvent un problème géodésique sur l'ellipsoïde, par les formules de Vincenty en dix itérations
déroulées, comme PostGIS sur le type `geography`. Comparés à GeographicLib (`geod` de PROJ), les azimuts concordent
à 1e-9 degré près aux latitudes moyennes, et les points projetés à 1e-6 m près à 250 km. Les points presque
antipodaux (distants d'environ 20 000 km) sont moins exacts (3e-4 degré) : c'est une limite connue de la méthode de
Vincenty.

Sur des coordonnées projetées (dès qu'une coordonnée d'un point dépasse 360 en valeur absolue, voir
[Mesures](st_measures.md)), les deux fonctions calculent dans le plan, dans les unités des coordonnées, comme PostGIS
sur le type `geometry`. `spatial.azimuth` vaut alors atan2(dx, dy), dans le sens horaire à partir de l'axe des y, et
`spatial.project` déplace le point de d sin(azimut), d cos(azimut).

| Fonction | Renvoie |
|---|---|
| [`spatial.azimuth`](#spatialazimuth) | float64 |
| [`spatial.project`](#spatialproject) | Point |

## spatial.azimuth {#spatialazimuth}

```
spatial.azimuth(a Point, b Point) -> float64
```

PostGIS : `ST_Azimuth(geog, geog)`.

La direction de la géodésique qui va de `a` vers `b`, mesurée au point `a`, en radians, dans le sens horaire à partir
du nord, dans [0, 2π) ; null quand `a` et `b` sont le même point.

Différence avec PostGIS : sur le type `geometry`, PostGIS renvoie l'angle planaire ; l'extension renvoie l'azimut
géodésique, comme sur le type `geography`.

Exemple (en degrés) :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.azimuth(spatial.point(-73, 45), spatial.point(-72, 46)) * 180.0 / pi()"
```
```mdtest-output
34.7604069643036
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Dans quelle direction se trouve Lévis, vue du Château Frontenac ?** L'azimut, en degrés, à partir du nord et dans le
sens horaire :

```mdtest-command dir=lib
super -s -c "import spatial values round(spatial.azimuth(spatial.point(-71.2054, 46.8118), spatial.point(-71.1817, 46.8033)) * 180 / pi())"
```
```mdtest-output
118.
```

Environ 118°, soit à l'est-sud-est, de l'autre côté du fleuve.

---

**Le cap de chaque tronçon d'une rivière**, calculé à partir de ses positions (les points où elle change de
direction) :

```mdtest-command dir=lib
super -s -c "import spatial values [[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82]] | values [round(spatial.azimuth(spatial.point(this[0][0], this[0][1]), spatial.point(this[1][0], this[1][1])) * 180 / pi()), round(spatial.azimuth(spatial.point(this[1][0], this[1][1]), spatial.point(this[2][0], this[2][1])) * 180 / pi()), round(spatial.azimuth(spatial.point(this[2][0], this[2][1]), spatial.point(this[3][0], this[3][1])) * 180 / pi())]"
```
```mdtest-output
[126.,110.,110.]
```

## spatial.project {#spatialproject}

```
spatial.project(p Point, d number, azimuth number) -> Point
```

PostGIS : `ST_Project(geog, distance, azimuth)`.

Le point situé à `d` mètres de `p`, le long de la géodésique qui part de `p` dans la direction `azimuth` (en radians,
dans le sens horaire à partir du nord). La longitude est ramenée dans [-180, 180].

Exemple :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.project(spatial.point(-73, 45), 135869.091, 34.7604069643 * pi() / 180.0)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-72.00000000185008,45.99999999819076]}::spatial.Point
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Un point à 500 m en aval** d'une station, dans la direction de la rivière (azimut de 110°), par exemple pour
placer un deuxième échantillon :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.project(spatial.point(-71.29, 46.83), 500, 110 * pi() / 180) | values {lon:round(this.coordinates[0] * 1e5) / 1e5, lat:round(this.coordinates[1] * 1e5) / 1e5}"
```
```mdtest-output
{lon:-71.28384,lat:46.82846}
```

## Voir aussi {#see-also}

- [spatial.distance](st_measures.md#spatialdistance)
- T. Vincenty, *Direct and inverse solutions of geodesics on the ellipsoid*, Survey Review 23 (1975)
