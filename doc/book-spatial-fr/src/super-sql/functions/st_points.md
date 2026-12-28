# Médiane, grille carrée, points aléatoires {#median-square-grid-random-points}

*Fonctions et un opérateur*

La médiane géométrique d'un ensemble de points, une grille carrée sur une géométrie, des points aléatoires dans un
polygone : trois fonctions de PostGIS

Bibliothèque : `geo-points.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`,
`st-extra.spq` et `geo-stats.spq`). Les exemples s'exécutent dans le répertoire `lib/`. Toutes ces fonctions
calculent dans le plan, sur les coordonnées brutes (en degrés pour la longitude et la latitude), comme avec le type
`geometry` de PostGIS. Pour obtenir une médiane en mètres, projetez d'abord avec [st_transform](st_transform.md).

| Nom | Genre | Renvoie | PostGIS |
|---|---|---|---|
| [`st_geometricmedian`](#st_geometricmedian-geo_geometric_median) | fonction | Point | `ST_GeometricMedian` |
| [`geo_geometric_median`](#st_geometricmedian-geo_geometric_median) | fonction | Point | `ST_GeometricMedian` avec des poids M |
| [`geo_square_grid`](#geo_square_grid) | opérateur | `{...row, i, j, cell: Polygon}` | `ST_SquareGrid` |
| [`st_generatepoints`](#st_generatepoints) | fonction | MultiPoint | `ST_GeneratePoints` avec une graine |

## st_geometricmedian, geo_geometric_median {#st_geometricmedian-geo_geometric_median}

```
st_geometricmedian(g MultiPoint, tolerance float64, max_iter int64, fail_if_not_converged bool) -> Point
geo_geometric_median(g MultiPoint, weights [float64], tolerance float64, max_iter int64, fail bool) -> Point
```

PostGIS : `ST_GeometricMedian(geom, tolerance, max_iter, fail_if_not_converged)`. PostGIS lit les poids dans les
valeurs M ; l'extension les lit dans un tableau distinct, car le GeoJSON ne prévoit pas de valeur M. R :
`Gmedian::Weiszfeld` (même algorithme).

Renvoie le point qui minimise la somme (pondérée) des distances aux points. Contrairement à la moyenne, la médiane est
peu sensible à un point éloigné. La fonction reproduit fidèlement l'algorithme de PostGIS
(`liblwgeom/lwgeom_median.c`). Elle part de la moyenne pondérée, puis applique les itérations de Weiszfeld, avec la
correction de Vardi et Zhang lorsque le point courant coïncide avec l'un des points. Elle s'arrête lorsque la somme
pondérée des distances diminue de moins de `tolerance`, ou après `max_iter` itérations. Une tolérance null prend la
valeur par défaut de PostGIS : 1e-6 × le plus petit côté du rectangle englobant (au moins 1e-8). Si l'algorithme n'a pas
convergé après `max_iter` itérations, `fail` à vrai produit une erreur, et `fail` à faux renvoie le dernier point.
**Limite actuelle :** dans l'extension, `max_iter` vaut au plus 1 000, car chaque itération est un appel récursif
(PostGIS fixe la valeur par défaut à 10 000). La fonction écarte les points de poids 0 ; un poids négatif produit une
erreur. Un Point est renvoyé tel quel, et un MultiPoint vide produit un Point vide. La fonction ne traite que la 2D,
alors que PostGIS traite aussi la 3D.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, null, 1000, false)"
```
```mdtest-output
{type:"Point",coordinates:[25.01778421249728,25.01778421249728]}
```

La documentation de PostGIS donne `POINT(25.01778421249728 25.01778421249728)` pour cet exemple ; la moyenne, elle,
vaut (62,5 ; 62,5).

### Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**Où placer un service commun à quatre écoles ?** La médiane géométrique est le point qui minimise la distance totale
aux écoles. Le calcul est planaire, en degrés, mais demeure suffisamment précis sur quelques kilomètres :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_geometricmedian({type:'MultiPoint',coordinates:[[-71.30,46.835],[-71.28,46.85],[-71.26,46.84],[-71.22,46.81]]}, 1e-9, 1000, false) | values {lon:round(this.coordinates[0] * 1e4) / 1e4, lat:round(this.coordinates[1] * 1e4) / 1e4}"
```
```mdtest-output
{lon:-71.2642,lat:46.8395}
```

---

**La même médiane, pondérée par l'effectif scolaire** (fictif) : les écoles les plus importantes attirent le point
vers elles. Le poids de l'école de 900 élèves dépasse celui des trois autres réunies (750) : la médiane coïncide donc
avec cette école.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values geo_geometric_median({type:'MultiPoint',coordinates:[[-71.30,46.835],[-71.28,46.85],[-71.26,46.84],[-71.22,46.81]]}, [300.0, 200.0, 250.0, 900.0], 1e-9, 1000, false) | values {lon:round(this.coordinates[0] * 1e4) / 1e4, lat:round(this.coordinates[1] * 1e4) / 1e4}"
```
```mdtest-output
{lon:-71.22,lat:46.81}
```

## geo_square_grid {#geo_square_grid}

```
geo_square_grid <size>
entrée:  {geometry: toute géométrie, ...}
sortie:  {...row, i: int64, j: int64, cell: Polygon}     (une ligne par carré)
```

PostGIS : `ST_SquareGrid(size, bounds)`.

Produit les carrés de côté `<size>` (dans l'unité des coordonnées), sur une grille d'origine (0 ; 0), qui couvrent le
rectangle englobant de la géométrie de chaque ligne. Comme dans PostGIS, les colonnes vont de `floor(xmin / size)` à
`floor(xmax / size)`, et les rangées de même. Le carré `(i, j)` va de `(i size, j size)` à
`((i + 1) size, (j + 1) size)` ; comme PostGIS, l'opérateur le trace dans le sens horaire à partir de son coin
inférieur gauche. Les carrés couvrent le rectangle englobant, et non la géométrie : il revient à l'utilisateur de ne
conserver, au moyen de son propre test, que ceux qui rencontrent la géométrie. Les carrés sont produits triés par
`i`, puis par `j`. Un `<size>` nul ou négatif, ou une géométrie vide, ne produit aucune ligne ; au-delà de
1 048 576 carrés, l'opérateur produit une erreur. PostGIS lit le rectangle englobant en simple précision, arrondi
vers l'extérieur : lorsqu'une borne coïncide avec une ligne de la grille, à cet arrondi près, PostGIS peut donc
produire une colonne ou une rangée supplémentaire.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {name:'trait', geometry:{type:'LineString',coordinates:[[-71.25,46.81],[-71.21,46.83]]}} | geo_square_grid 0.02 | values {name, i, j, cell}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{name:"trait",i:-3563,j:2340,cell:{coordinates:[[[-71.26,46.800000000000004],[-71.26,46.82],[-71.24,46.82],[-71.24,46.800000000000004],[-71.26,46.800000000000004]]]}::Polygon}
{name:"trait",i:-3563,j:2341,cell:{coordinates:[[[-71.26,46.82],[-71.26,46.84],[-71.24,46.84],[-71.24,46.82],[-71.26,46.82]]]}::Polygon}
{name:"trait",i:-3562,j:2340,cell:{coordinates:[[[-71.24,46.800000000000004],[-71.24,46.82],[-71.22,46.82],[-71.22,46.800000000000004],[-71.24,46.800000000000004]]]}::Polygon}
{name:"trait",i:-3562,j:2341,cell:{coordinates:[[[-71.24,46.82],[-71.24,46.84],[-71.22,46.84],[-71.22,46.82],[-71.24,46.82]]]}::Polygon}
{name:"trait",i:-3561,j:2340,cell:{coordinates:[[[-71.22,46.800000000000004],[-71.22,46.82],[-71.2,46.82],[-71.2,46.800000000000004],[-71.22,46.800000000000004]]]}::Polygon}
{name:"trait",i:-3561,j:2341,cell:{coordinates:[[[-71.22,46.82],[-71.22,46.84],[-71.2,46.84],[-71.2,46.82],[-71.22,46.82]]]}::Polygon}
```

Comme dans PostGIS, les coins valent `i × size` et `j × size`, calculés en virgule flottante : 2 340 × 0,02 donne
46,800000000000004.

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**Compter les terrains contaminés dans une grille de carrés** de 0,05° superposée à une municipalité, afin de
cartographier les dénombrements. La première requête produit les carrés ; la seconde compte les terrains de chaque
carré d'après leurs indices :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  values {name:'Lévis', geometry:{type:'Polygon',coordinates:[[[-71.29,46.71],[-71.11,46.71],[-71.11,46.79],[-71.29,46.79],[-71.29,46.71]]]}}
  | geo_square_grid 0.05 | count()"
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  values [-71.27, 46.72], [-71.26, 46.73], [-71.18, 46.78], [-71.12, 46.71], [-71.265, 46.725]
  | values {i:floor(this[0] / 0.05)::int64, j:floor(this[1] / 0.05)::int64} | aggregate sites:=count() by i, j | sort -r sites"
```
```mdtest-output
8
{i:-1426,j:934,sites:3}
{i:-1424,j:935,sites:1}
{i:-1423,j:934,sites:1}
```

Huit carrés de 0,05° (4 sur 2) couvrent la municipalité. Un terrain appartient au carré
`(floor(lon / size), floor(lat / size))` : le dénombrement n'exige donc aucun test géométrique, et son résultat se
joint aux carrés sur `i` et `j`.

## st_generatepoints {#st_generatepoints}

```
st_generatepoints(g Polygon | MultiPolygon, npoints int64, seed int64) -> MultiPoint
```

PostGIS : `ST_GeneratePoints(g, npoints, seed)`.

Tire au hasard `npoints` points, uniformément répartis dans le plan des coordonnées, à l'intérieur du polygone ou sur
sa frontière (trous exclus). L'uniformité s'entend dans l'espace des coordonnées : près du pôle, un degré carré couvre
au sol une superficie moindre qu'à l'équateur. Des points en longitude et latitude sont donc d'autant plus denses au
sol qu'ils sont proches du pôle. Pour obtenir des points uniformément répartis en superficie, projetez d'abord le
polygone ([st_transform](st_transform.md)), puis reconvertissez les points.

Chaque candidat `k` consomme trois tirages. Le tirage `3k` choisit l'un des polygones d'un MultiPolygon, avec une
probabilité proportionnelle à sa superficie ; les tirages `3k + 1` et `3k + 2` donnent x et y dans le rectangle
englobant de ce polygone. La fonction conserve le candidat s'il se trouve dans ce polygone, et renvoie les `npoints`
premiers candidats conservés, dans l'ordre de `k`. Elle produit les candidats par lots, dont la taille dépend de la
proportion de leur rectangle englobant qu'occupent les polygones. **Limite actuelle :** si un polygone occupe une
part si faible de son rectangle englobant (une languette le long d'une diagonale, par exemple) qu'il faudrait plus de
524 288 candidats, la fonction produit immédiatement une erreur au lieu de calculer pendant plusieurs minutes :
demandez moins de points, ou découpez le polygone.

La même graine (un entier supérieur ou égal à 1) produit les mêmes points sur tous les moteurs ; il n'existe pas de
forme sans graine. Le générateur diffère de celui de PostGIS : pour une même graine, les points diffèrent donc de ceux
de PostGIS. Il ne s'agit pas non plus du `random()` de SuperDB : les points d'une graine restent ainsi identiques,
quelles que soient les évolutions de cette fonction. Il s'agit du générateur combiné de L'Ecuyer (1988) : `s1 ← 40014 s1
mod 2147483563`, `s2 ← 40692 s2 mod 2147483399`, `u = ((s1 - s2) mod 2147483562) / 2147483563` (0 compte pour
2147483562). Chaque graine a son propre flux, détaché par saut en avant, comme dans le progiciel de L'Ecuyer et Côté
(1991). À partir de `s1 = s2 = 12345`, le flux d'une graine commence `seed × 2^40` pas plus loin. Des graines voisines
produisent donc des points indépendants, et les flux des graines 1 à 2 097 152 ne se chevauchent pas sur 2^40 tirages.
La fonction calcule directement le tirage `k` d'un flux (`40014^(k + 1) mod m`, par exponentiation rapide), sans
parcourir la suite. Ce générateur convient à l'échantillonnage et aux tests, mais n'est pas un générateur
cryptographique. Un `npoints` de 0 produit un MultiPoint vide. Produisent une erreur : une graine ou un `npoints` qui
n'est pas un entier, une graine inférieure à 1, une géométrie autre qu'un polygone et un polygone sans superficie.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_generatepoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}, 3, 42)"
```
```mdtest-output
{type:"MultiPoint",coordinates:[[-71.22457817354666,46.85140042820434],[-71.23694294436842,46.80277741171237],[-71.22501453972713,46.85360995454567]]}
```

### Usages courants {#common-uses-2}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**Points aléatoires dans un parc**, pour un échantillonnage sur le terrain ou pour comparer un semis de points à une
répartition aléatoire. La graine rend le tirage reproductible :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_generatepoints({type:'Polygon',coordinates:[[[-71.55,47.05],[-71.25,47.05],[-71.25,47.45],[-71.55,47.45],[-71.55,47.05]]]}, 5, 42) | unnest this.coordinates | values {lon:round(this[0] * 1e4) / 1e4, lat:round(this[1] * 1e4) / 1e4}"
```
```mdtest-output
{lon:-71.4635,lat:47.4112}
{lon:-71.3237,lat:47.2556}
{lon:-71.5054,lat:47.3373}
{lon:-71.5317,lat:47.1531}
{lon:-71.3904,lat:47.3648}
```
