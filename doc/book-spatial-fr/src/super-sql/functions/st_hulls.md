# Enveloppes et formes englobantes {#hulls-and-enclosing-shapes}

*Fonctions et un opérateur*

L'enveloppe convexe, le plus petit cercle englobant, le plus petit rectangle d'orientation quelconque, le plus grand
cercle inscrit dans un polygone

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-hull.spq`. Les exemples
s'exécutent dans le dossier `lib/`. Les cinq effectuent leurs calculs dans le plan, en degrés, comme le fait PostGIS
avec le type `geometry` en EPSG:4326.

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

Renvoie le plus petit polygone convexe qui contient toutes les positions de la géométrie, sur la grille de 1e-7 degré.
La fonction écarte d'abord les positions situées nettement à l'intérieur : suivant la méthode d'Akl et Toussaint, ce
sont celles qui se trouvent dans le polygone des points extrêmes selon 16 directions. Chaque position restante devient
un sommet de l'enveloppe si aucune paire d'autres positions ne l'enferme à l'intérieur ; un produit vectoriel exact
calculé sur des entiers en décide. Des positions alignées donnent une LineString, et une position seule, un Point. Sur
des ensembles aléatoires d'au plus 2 000 points, la fonction obtient la même enveloppe que GEOS ; GEOS conserve parfois
un sommet aligné avec ses voisins à 1e-17 près.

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

Calcule le plus petit cercle qui contient la géométrie ; son rayon s'exprime en degrés. Seuls les sommets de l'enveloppe
convexe peuvent toucher ce cercle. La fonction écarte ceux qui sont trop proches du milieu de la paire la plus éloignée
pour être déterminants, puis évalue les cercles qui passent par deux ou trois des sommets restants : le résultat est le
plus petit cercle qui les contient tous. Cette méthode ne requiert pas de boucle, alors que l'algorithme de Welzl en
exige une. `st_minimumboundingcircle` trace le cercle avec `4 q` côtés (PostGIS en emploie 48 par défaut). Sur 60
ensembles aléatoires, la fonction trouve le même cercle que l'algorithme de Welzl, à 1e-11 près en valeur relative.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_minimumboundingradius({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9]]})"
```
```mdtest-output
{center:{type:"Point",coordinates:[-71.25,46.8375]},radius:0.06249999999999912}
```

Comme le triangle n'a pas d'angle obtus, le cercle passe par ses trois positions (le rayon vaut 0,0625, aux derniers
chiffres près). Ce rayon s'exprime en degrés. Or, à cette latitude, un degré de longitude vaut environ 0,68 degré de
latitude : au sol, la forme obtenue n'est donc pas un cercle.

## st_orientedenvelope {#st_orientedenvelope}

```
st_orientedenvelope(g geometry) -> Polygon | LineString | Point
```

PostGIS : `ST_OrientedEnvelope(geom)`.

Renvoie le rectangle de plus petite superficie, d'orientation quelconque, qui contient la géométrie. Comme l'un de ses
côtés repose toujours sur une arête de l'enveloppe convexe, la fonction évalue chacune de ces arêtes. Sur
45 ensembles aléatoires, elle obtient la même superficie que GEOS, à 3e-10 près en valeur relative.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_orientedenvelope({type:'MultiPoint',coordinates:[[0,0],[2,2],[3,1],[1,-1]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[0.,0.],[0.9999999999999998,-0.9999999999999998],[2.999999999999999,0.9999999999999998],[1.9999999999999996,1.9999999999999996],[0.,0.]]]}
```

Les quatre positions forment les coins d'un rectangle incliné à 45° (côtés de √2 et de 2√2). L'enveloppe est donc ce
rectangle, d'une superficie de 4, contre 9 pour le rectangle englobant. Les écarts d'environ 1e-16 dans les
chiffres résultent de la rotation.

## geo_maximum_inscribed_circle {#geo_maximum_inscribed_circle}

```
geo_maximum_inscribed_circle
```
```
entrée: {fid, geometry (Polygon ou MultiPolygon)}
sortie: {fid, center: Point, nearest: Point, radius: float64}
```

PostGIS : `ST_MaximumInscribedCircle(geom)`.

Calcule le plus grand cercle inscrit dans le polygone. Son centre est le point le plus éloigné de la frontière (trous
compris), un emplacement approprié pour une étiquette ; `nearest` est le point de la frontière qui limite le cercle.
Comme dans GEOS (la méthode « polylabel »), l'opérateur couvre le rectangle englobant du polygone de cellules carrées,
puis les raffine : à chacune des 12 itérations, il conserve les cellules susceptibles de contenir un meilleur centre et
les subdivise en quatre. Le centre obtenu se trouve alors à moins d'un 4 000e de la taille du rectangle englobant du
meilleur centre possible ; par défaut, GEOS tolère un 1 000e du rectangle englobant. Sur les 41 arrondissements du
Québec, le rayon concorde avec celui de GEOS (pour une tolérance de 1e-5 degré) à 4e-4 près en valeur relative, et à
6e-5 près en moyenne. Il s'agit d'un opérateur plutôt que d'une fonction, parce que chaque itération traite un grand
nombre de cellules à la fois. Une géométrie null ou vide ne produit aucune ligne. Une valeur qui n'est pas une géométrie
valide, ou qui est d'un autre genre, produit une ligne portant l'erreur `{message, on}` dans `center`, `nearest` et
`radius`. `center` et `nearest` prennent la forme de l'argument : GeoJSON pour un polygone GeoJSON, typée pour un
polygone typé.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values {fid:1, geometry:{type:'Polygon', coordinates:[[[0,0],[4,0],[4,2],[0,2],[0,0]]]}} | geo_maximum_inscribed_circle | values {fid, center:center.coordinates, radius}"
```
```mdtest-output
{fid:1,center:[3.0001220703125,1.0001220703125],radius:0.9998779296875}
```

Tout centre situé sur la ligne médiane, entre x = 1 et x = 3, serait valable ; le rayon vaut 1, à la tolérance près.

## Voir aussi {#see-also}

- [st_centroid](st_centroid.md), [geo_point_on_surface](../operators/geo_point_on_surface.md)
- [geo_makevalid](../multi-step/geo_makevalid.md) : la réparation des polygones non valides
- PostGIS : [ST_ConvexHull](https://postgis.net/docs/ST_ConvexHull.html),
  [ST_MinimumBoundingCircle](https://postgis.net/docs/ST_MinimumBoundingCircle.html),
  [ST_OrientedEnvelope](https://postgis.net/docs/ST_OrientedEnvelope.html),
  [ST_MaximumInscribedCircle](https://postgis.net/docs/ST_MaximumInscribedCircle.html)
