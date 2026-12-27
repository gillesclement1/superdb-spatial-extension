# Médiane, grille carrée, points aléatoires {#median-square-grid-random-points}

*Fonctions et un opérateur*

La médiane géométrique de points, une grille carrée sur une géométrie, des points aléatoires dans un polygone : trois
fonctions de PostGIS

Bibliothèque : `geo-points.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` et
`geo-stats.spq`).  Les exemples s'exécutent dans le dossier `lib/`.  Toutes sont planaires, sur les coordonnées telles
quelles (en degrés pour la longitude et la latitude), comme PostGIS sur `geometry` : projetez d'abord avec
[st_transform](st_transform.md) pour obtenir une médiane en mètres.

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

PostGIS : `ST_GeometricMedian(geom, tolerance, max_iter, fail_if_not_converged)` ; les poids sont les valeurs M dans
PostGIS, un tableau distinct ici (le GeoJSON n'a pas de M).  R : `Gmedian::Weiszfeld` (même algorithme).

Le point qui minimise la somme (pondérée) des distances aux points : contrairement à la moyenne, un point éloigné ne
l'entraîne pas.  L'algorithme de PostGIS pas à pas (`liblwgeom/lwgeom_median.c`) : départ à la moyenne pondérée, puis les
pas de Weiszfeld, avec la correction de Vardi et Zhang quand le point courant est l'un des points ; arrêt quand la somme
pondérée des distances baisse de moins de `tolerance`, ou après `max_iter` pas.  Une tolérance null prend la valeur par
défaut de PostGIS, 1e-6 × le plus petit côté de la boîte englobante (au moins 1e-8).  Quand `max_iter` pas n'ont pas
convergé, `fail` vrai donne une erreur, faux le dernier point.  `max_iter` vaut au plus 1 000 ici (chaque pas est un appel
récursif ; la valeur par défaut de PostGIS est 10 000).  Les points de poids 0 sont écartés, un poids négatif est une
erreur ; un Point se donne lui-même, un MultiPoint vide un Point vide.  En 2D seulement (PostGIS traite aussi la 3D).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, null, 1000, false)"
```
```mdtest-output
{type:"Point",coordinates:[25.01778421249728,25.01778421249728]}
```

La documentation de PostGIS donne `POINT(25.01778421249728 25.01778421249728)` pour cet exemple ; la moyenne est
(62,5 ; 62,5).

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**Où placer un service pour quatre écoles ?**  La médiane géométrique est le point dont la distance totale aux écoles est la plus petite (planaire, en degrés, assez juste sur quelques km) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_geometricmedian({type:'MultiPoint',coordinates:[[-71.30,46.835],[-71.28,46.85],[-71.26,46.84],[-71.22,46.81]]}, 1e-9, 1000, false) | values {lon:round(this.coordinates[0] * 1e4) / 1e4, lat:round(this.coordinates[1] * 1e4) / 1e4}"
```
```mdtest-output
{lon:-71.2642,lat:46.8395}
```

---

**La même, pondérée par l'effectif scolaire** (inventé) : les plus grandes écoles attirent le point vers elles.  Ici,
l'école de 900 élèves pèse plus que les trois autres ensemble (750), et la médiane tombe sur cette école.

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

Les carrés de côté `<size>` (dans les unités des coordonnées) de la grille d'origine (0 ; 0) qui couvrent la boîte
englobante de la géométrie de chaque ligne : colonnes `floor(xmin / size)` à `floor(xmax / size)`, rangées de même, comme
dans PostGIS ; le carré `(i, j)` va de `(i size, j size)` à `((i + 1) size, (j + 1) size)`, tracé dans le sens horaire à
partir de son coin inférieur gauche, comme PostGIS l'écrit.  Les carrés couvrent la boîte, pas la géométrie : gardez ceux
qui la rencontrent avec votre propre test.  Triés par `i`, `j`.  Un `<size>` de 0 ou moins, ou une géométrie vide, ne
donne aucune ligne ; plus de 1 048 576 carrés, une erreur.  PostGIS lit la boîte en simple précision, arrondie vers
l'extérieur : une borne qui tombe sur une ligne de la grille à cet arrondi près peut donner à PostGIS une colonne ou une
rangée de plus.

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

Les coins valent `i × size` et `j × size` calculés en virgule flottante, comme dans PostGIS : 2 340 × 0,02 donne
46,800000000000004.

### Usages courants {#common-uses-1}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**Compter les terrains contaminés dans une grille de carrés** de 0,05° sur une municipalité, pour une carte des comptes : les carrés, puis les terrains de chacun d'après leurs indices.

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

8 carrés de 0,05° (4 sur 2) couvrent la municipalité.  Un terrain tombe dans le carré `(floor(lon / size), floor(lat /
size))` : le compte n'exige aucun test géométrique, et se joint aux carrés sur `i` et `j`.

## st_generatepoints {#st_generatepoints}

```
st_generatepoints(g Polygon | MultiPolygon, npoints int64, seed int64) -> MultiPoint
```

PostGIS : `ST_GeneratePoints(g, npoints, seed)`.

`npoints` points tirés au hasard, uniformément dans le plan des coordonnées, à l'intérieur du polygone ou sur sa frontière
(trous exclus).  Uniformes dans les coordonnées : en degrés, un degré carré près du pôle est plus petit au sol qu'à
l'équateur ; des points en longitude et latitude sont donc plus denses au sol vers le pôle.  Projetez d'abord le polygone
([st_transform](st_transform.md)) pour obtenir des points uniformes en superficie, puis reprojetez les points.

Chaque candidat `k` utilise trois tirages : le tirage `3k` choisit un polygone d'un MultiPolygon avec une probabilité
proportionnelle à sa superficie, les tirages `3k + 1` et `3k + 2` donnent x et y dans la boîte englobante de ce polygone,
et le candidat est gardé quand il tombe dans ce polygone ; les `npoints` premiers gardés, dans l'ordre de `k`.  Les
candidats vont par lots dont la taille dépend de la part des boîtes que remplissent les polygones ; un polygone qui remplit
si peu sa boîte (une languette le long d'une diagonale) qu'il faudrait plus de 524 288 candidats donne aussitôt une
erreur, plutôt que des minutes de travail : demandez moins de points, ou coupez-le.

La même graine (un entier, 1 ou plus) donne les mêmes points, sur tous les moteurs ; il n'existe pas de forme sans graine.
Le générateur n'est pas celui de PostGIS : les points diffèrent donc de ceux de PostGIS pour la même graine.  Ce n'est pas
non plus le `random()` de SuperDB, pour que les points d'une graine restent les mêmes quoi qu'il advienne de cette
fonction : c'est le générateur combiné de L'Ecuyer (1988), `s1 ← 40014 s1 mod 2147483563`, `s2 ← 40692 s2 mod
2147483399`, `u = ((s1 - s2) mod 2147483562) / 2147483563` (0 compte pour 2147483562).  Chaque graine a son propre flux,
détaché par saut en avant comme dans le progiciel de L'Ecuyer et Côté (1991) : à partir de `s1 = s2 = 12345`, le flux
d'une graine commence `seed × 2^40` pas plus loin ; des graines voisines donnent donc des points sans lien, et les flux
des graines 1 à 2 097 152 ne se chevauchent pas sur 2^40 tirages.  Le tirage `k` d'un flux est calculé directement
(`40014^(k + 1) mod m` par élévation au carré), sans dérouler la suite.  Il convient à l'échantillonnage et aux tests ;
ce n'est pas un générateur cryptographique.  Un `npoints` de 0 donne un MultiPoint vide ; une graine ou un `npoints` qui
n'est pas un entier, une graine inférieure à 1, une géométrie autre qu'un polygone, ou un polygone sans superficie, une
erreur.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_generatepoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}, 3, 42)"
```
```mdtest-output
{type:"MultiPoint",coordinates:[[-71.22457817354666,46.85140042820434],[-71.23694294436842,46.80277741171237],[-71.22501453972713,46.85360995454567]]}
```

### Usages courants {#common-uses-2}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**Des points aléatoires dans un parc**, pour un échantillon sur le terrain ou pour comparer un semis au hasard (la graine les rend reproductibles) :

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
