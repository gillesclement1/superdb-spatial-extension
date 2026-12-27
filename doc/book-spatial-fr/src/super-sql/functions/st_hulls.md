# Enveloppes et formes englobantes {#hulls-and-enclosing-shapes}

*Fonctions et un opérateur*

l'enveloppe convexe, le plus petit cercle englobant, le plus petit rectangle d'orientation quelconque, le plus grand cercle
inscrit dans un polygone

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-hull.spq`.  Les exemples
s'exécutent dans le répertoire `lib/`.  Les cinq calculent dans le plan, en degrés, comme PostGIS sur `geometry` en
EPSG:4326.

| Nom | Genre | Renvoie |
|---|---|---|
| [`st_convexhull`](#st_convexhull) | fonction | Polygon, LineString ou Point |
| [`st_minimumboundingradius`](#st_minimumboundingradius-st_minimumboundingcircle) | fonction | `{center: Point, radius}` |
| [`st_minimumboundingcircle`](#st_minimumboundingradius-st_minimumboundingcircle) | fonction | Polygon |
| [`st_orientedenvelope`](#st_orientedenvelope) | fonction | Polygon, LineString ou Point |
| [`geo_maximum_inscribed_circle`](#geo_maximum_inscribed_circle) | opérateur | `{fid, center, nearest, radius}` |

## st_convexhull {#st_convexhull}

```
st_convexhull(g geometry) -> Polygon | LineString | Point
```

PostGIS : `ST_ConvexHull(geom)`.

Le plus petit polygone convexe qui contient chaque position de la géométrie, sur la grille de 1e-7 degré.  Les positions
situées loin à l'intérieur sont d'abord écartées (Akl–Toussaint : celles qui sont à l'intérieur du polygone des points
extrêmes dans 16 directions) ; chaque position restante est un sommet de l'enveloppe quand aucune paire d'autres
positions autour d'elle ne la laisse à l'intérieur (un produit vectoriel exact sur des entiers).  Des positions alignées
donnent une LineString, une position seule un Point.  Sur des ensembles aléatoires d'au plus 2 000 points, l'enveloppe
est celle de GEOS ; GEOS garde parfois un sommet aligné avec ses voisins à 1e-17 près.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_convexhull({type:'MultiPoint',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.25,46.85],[-71.2,46.9],[-71.3,46.9],[-71.22,46.82]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}
```

## st_minimumboundingradius, st_minimumboundingcircle {#st_minimumboundingradius-st_minimumboundingcircle}

```
st_minimumboundingradius(g geometry) -> {center: Point, radius: float64}
st_minimumboundingcircle(g geometry, q int64) -> Polygon
```

PostGIS : `ST_MinimumBoundingRadius(geom)`, `ST_MinimumBoundingCircle(geom, q)`.

Le plus petit cercle qui contient la géométrie, son rayon en degrés.  Seuls les sommets de l'enveloppe peuvent le toucher ;
parmi eux, ceux qui sont trop près du milieu de la paire la plus éloignée pour compter sont écartés, et les cercles qui
passent par deux ou trois des autres sont essayés : le plus petit qui les contient tous est la réponse (aucune boucle
n'est nécessaire, alors que l'algorithme de Welzl en emploie une).  `st_minimumboundingcircle` le trace avec `4 q` côtés
(PostGIS en emploie 48 par défaut).  Comparé à l'algorithme de Welzl sur 60 ensembles aléatoires : le même cercle, à 1e-11
près en valeur relative.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_minimumboundingradius({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9]]})"
```
```mdtest-output
{center:{type:"Point",coordinates:[-71.25,46.8375]},radius:0.06249999999999912}
```

Le triangle n'a pas d'angle obtus : le cercle passe donc par ses trois positions (rayon de 0,0625, aux derniers chiffres
près).  Le rayon est en degrés : à cette latitude, un degré de longitude vaut environ 0,68 degré de latitude ; au sol, la
forme n'est donc pas un cercle.

## st_orientedenvelope {#st_orientedenvelope}

```
st_orientedenvelope(g geometry) -> Polygon | LineString | Point
```

PostGIS : `ST_OrientedEnvelope(geom)`.

Le rectangle de plus petite superficie, d'orientation quelconque, qui contient la géométrie.  L'un de ses côtés repose sur
une arête de l'enveloppe convexe : chaque arête de l'enveloppe est donc essayée.  Comparé à GEOS sur 45 ensembles
aléatoires : la même superficie, à 3e-10 près en valeur relative.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_orientedenvelope({type:'MultiPoint',coordinates:[[0,0],[2,2],[3,1],[1,-1]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[0.,0.],[0.9999999999999998,-0.9999999999999998],[2.999999999999999,0.9999999999999998],[1.9999999999999996,1.9999999999999996],[0.,0.]]]}
```

Les quatre positions sont les coins d'un rectangle à 45° (côtés de √2 et de 2√2) : l'enveloppe est donc ce rectangle, de
superficie 4 contre 9 pour la boîte englobante ; les chiffres décalés d'environ 1e-16 viennent de la rotation.

## geo_maximum_inscribed_circle {#geo_maximum_inscribed_circle}

```
geo_maximum_inscribed_circle
```
```
entrée: {fid, geometry (Polygon ou MultiPolygon)}
sortie: {fid, center: Point, nearest: Point, radius: float64}
```

PostGIS : `ST_MaximumInscribedCircle(geom)`.

Le plus grand cercle à l'intérieur du polygone : son centre est le point le plus éloigné de la frontière (trous compris),
un bon endroit pour une étiquette ; `nearest` est le point de la frontière qui le limite.  Comme dans GEOS (la méthode
« polylabel »), des cellules carrées couvrent la boîte du polygone et sont raffinées : chacun des 12 tours garde les
cellules qui pourraient encore contenir un meilleur centre et les coupe en quatre.  Le centre est alors à moins de la
taille de la boîte / 4 000 du meilleur ; la tolérance par défaut de GEOS est la boîte / 1 000.  Sur les 41 arrondissements
du Québec, le rayon est celui de GEOS (avec une tolérance de 1e-5 degré) à 4e-4 près en valeur relative, 6e-5 en moyenne.  Un opérateur plutôt qu'une fonction, parce que les tours traitent beaucoup de cellules à
la fois.  Une géométrie null ou vide ne donne aucune ligne ; une valeur qui n'est pas une géométrie valide, ou d'un autre
genre, donne la ligne avec l'erreur `{message, on}` dans `center`, `nearest` et `radius`.  `center` et `nearest` ont la
forme de l'argument (GeoJSON pour un polygone GeoJSON, typée pour un polygone typé).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values {fid:1, geometry:{type:'Polygon', coordinates:[[[0,0],[4,0],[4,2],[0,2],[0,0]]]}} | geo_maximum_inscribed_circle | values {fid, center:center.coordinates, radius}"
```
```mdtest-output
{fid:1,center:[3.0001220703125,1.0001220703125],radius:0.9998779296875}
```

N'importe quel centre sur la ligne médiane, entre x = 1 et x = 3, conviendrait ; le rayon est égal à 1, à la tolérance près.

## Voir aussi {#see-also}

- [st_centroid](st_centroid.md), [geo_point_on_surface](../operators/geo_point_on_surface.md)
- [geo_makevalid](../multi-step/geo_makevalid.md), la réparation des polygones non valides
- PostGIS [ST_ConvexHull](https://postgis.net/docs/ST_ConvexHull.html),
  [ST_MinimumBoundingCircle](https://postgis.net/docs/ST_MinimumBoundingCircle.html),
  [ST_OrientedEnvelope](https://postgis.net/docs/ST_OrientedEnvelope.html),
  [ST_MaximumInscribedCircle](https://postgis.net/docs/ST_MaximumInscribedCircle.html)
