# Comparer deux géométries {#comparing-two-geometries}

*Fonctions*

La distance de Hausdorff, la distance de Fréchet, la plus grande distance et la plus longue ligne entre deux géométries

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-compare.spq`. Les exemples
s'exécutent dans le dossier `lib/`. Le calcul est planaire et s'effectue dans l'unité des coordonnées (des degrés),
comme avec le type `geometry` de PostGIS en EPSG:4326. Ces fonctions comparent chaque sommet d'une géométrie à l'autre
géométrie, en O(n m) pour n et m positions : elles conviennent à des géométries d'au plus quelques milliers de positions
chacune.

| Fonction | Renvoie |
|---|---|
| [`st_hausdorffdistance`](#st_hausdorffdistance) | float64 |
| [`st_maxdistance`](#st_maxdistance-st_longestline) | float64 |
| [`st_longestline`](#st_maxdistance-st_longestline) | LineString |
| [`geo-frechet.sh`](#geo-frechetsh) (plusieurs étapes) | `{..., d}` |

## st_hausdorffdistance {#st_hausdorffdistance}

```
st_hausdorffdistance(a geometry, b geometry) -> float64
```

PostGIS : `ST_HausdorffDistance(a, b)`.

Mesure l'écart maximal entre deux géométries : la plus grande distance entre un sommet de l'une des géométries et le
tracé de l'autre. Il s'agit de la distance de Hausdorff discrète de GEOS ; comme GEOS, la fonction mesure la distance
d'un sommet situé à l'intérieur d'un polygone jusqu'aux anneaux de ce polygone. La forme densifiée,
`ST_HausdorffDistance(a, b, densifyFrac)`, n'est pas offerte. Sur 39 paires de polygones et de lignes, la fonction donne
la même valeur que GEOS.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values st_hausdorffdistance({type:'LineString',coordinates:[[0,0],[2,0]]}, {type:'LineString',coordinates:[[0,1],[1,2],[2,1]]})"
```
```mdtest-output
2.
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**De combien une rivière simplifiée s'écarte-t-elle de la rivière détaillée ?** L'exemple compare un tracé de 8
positions (comme au 1:20 000) à un tracé de 3 positions. Le résultat est en degrés : multipliez-le par environ 111 km
pour obtenir des mètres en latitude.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values round(st_hausdorffdistance({type:'LineString',coordinates:[[-71.37,46.86],[-71.35,46.852],[-71.33,46.84],[-71.31,46.836],[-71.29,46.83],[-71.27,46.823],[-71.25,46.82],[-71.22,46.82]]}, {type:'LineString',coordinates:[[-71.37,46.86],[-71.29,46.83],[-71.22,46.82]]}) * 1e6) / 1e6"
```
```mdtest-output
0.004682
```

L'écart atteint environ 0,005°, soit quelque 400 m : le tracé simplifié est trop grossier pour un test « à moins de
100 m d'un cours d'eau ». Cette comparaison entre les versions d'une couche aide à choisir l'échelle appropriée.

Pour un résultat en mètres, projetez d'abord les deux géométries (`st_transform(g, 4326, 32198)`). C'est de cette façon
que la carte de [geo_simplify](../operators/geo_simplify.md#common-uses) mesure la plus grande distance entre chaque
municipalité et son contour simplifié, à 100 m et à 500 m.

## st_maxdistance, st_longestline {#st_maxdistance-st_longestline}

```
st_maxdistance(a geometry, b geometry) -> float64
st_longestline(a geometry, b geometry) -> LineString
```

PostGIS : `ST_MaxDistance(a, b)`, `ST_LongestLine(a, b)`.

`st_maxdistance` renvoie la plus grande distance entre un point de `a` et un point de `b` ; cette distance est toujours
atteinte entre deux sommets. `st_longestline` renvoie la ligne qui relie ces deux points, de `a` vers `b`. Sur les
mêmes 39 paires, les deux fonctions s'accordent avec GEOS à 7e-18 degré près.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values {d:st_maxdistance(st_point(-71.2, 46.8), st_makeenvelope(-71.3, 46.7, -71.25, 46.75)), l:st_longestline(st_point(-71.2, 46.8), st_makeenvelope(-71.3, 46.7, -71.25, 46.75))}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{d:0.14142135623730148,l:{coordinates:[[-71.2,46.8],[-71.3,46.7]]}::LineString}
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**La plus grande dimension d'un lac**, soit la plus longue ligne entre deux points de son contour (ici le lac
Saint-Charles, tracé à main levée) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values {type:'Polygon',coordinates:[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]]]} | values {line:st_astext(st_longestline(this, this)), m:round(st_length(st_longestline(this, this)))}"
```
```mdtest-output
{line:"LINESTRING(-71.36 46.93,-71.39 46.9)",m:4043.}
```

## geo-frechet.sh {#geo-frechetsh}

*Opération en plusieurs étapes*

```
sh scripts/geo-frechet.sh INPUT OUTPUT
entrée:  paires {..., a: geometry, b: geometry}
sortie:  BSUP {..., a, b, d: float64}            (d null quand une géométrie est vide ; une erreur quand l'une est null, absente ou non valide)
```

PostGIS : `ST_FrechetDistance(a, b)` (la distance de Fréchet discrète de GEOS, sans densification).

La distance de Fréchet s'explique par l'image de deux marcheurs : l'un parcourt les positions de `a`, l'autre celles de
`b`. Tous deux avancent seulement, d'une position à la fois, l'un, l'autre ou les deux ensemble. `d` est la longueur de
la plus courte laisse qui leur permet de cheminer ensemble du début à la fin. Contrairement à la distance de Hausdorff,
la distance de Fréchet tient compte de l'ordre des positions : une ligne et son inverse sont séparées de toute leur
longueur. Comme GEOS, le script parcourt les positions dans l'ordre, puis les anneaux et les parties successivement.

**Méthode.** Le script applique la programmation dynamique d'Eiter et Mannila aux n × m paires de positions. Comme
SuperSQL ne dispose pas de boucle, chaque ligne de la matrice devient un calcul de préfixe : une cellule est la
précédente, bornée entre deux valeurs, et la composition de deux bornages reste un bornage. Ce calcul s'effectue en 12
passes de doublement, ce qui limite les lignes à 4096 positions. Le script de pilotage fait avancer chaque paire de 16
lignes par passe, jusqu'à ce que toutes les paires soient traitées ; la géométrie qui compte le moins de positions
fournit les lignes. Les distances sont conservées au carré pendant tout le calcul, et la racine carrée n'est extraite
qu'à la fin. Le calcul est lent sur les longues lignes : deux lignes de 700 et de 650 positions demandent environ 15 s.

Le script a été comparé à GEOS 3.15 (`geosop frechetDistance`) sur 44 paires (39 polygones et lignes, et
5 marches de 40 à 700 positions) : 43 résultats sont identiques. Sur la dernière paire, GEOS donne 1,0648 et le script
1,0473. Une vérification exhaustive des chemins pour cette longueur de laisse en trouve un : 1,0473 est donc bien le
minimum, et la valeur de GEOS est surestimée (depuis la version 3.13, son implémentation ne remplit qu'une partie de
la matrice).

```mdtest-command dir=lib
echo '{pair:1,a:{type:"LineString",coordinates:[[0,0],[1,0],[2,0]]},b:{type:"LineString",coordinates:[[0,1],[1,2],[2,1]]}}
{pair:2,a:{type:"LineString",coordinates:[[0,0],[10,0]]},b:{type:"LineString",coordinates:[[10,0],[0,0]]}}' > ~/pairs.sup
sh ../scripts/geo-frechet.sh ~/pairs.sup ~/fr.bsup
super -s -c "values {pair, d} | sort pair" ~/fr.bsup
```
```mdtest-output
{pair:1,d:2.}
{pair:2,d:10.}
```

Dans la paire 1, les marcheurs avancent de sommet en sommet, et les points (1 0) et (1 2), distants de 2, déterminent
la longueur de la laisse. La paire 2 réunit une ligne et son inverse, dont la distance de Hausdorff vaut 0. Comme la
distance est discrète, elle dépend des sommets, et non seulement du tracé. Sans le sommet (1 0), qui ne change
pourtant pas le tracé de la ligne a, la paire 1 donne √5 ≈ 2,236, comme GEOS.

### Usages courants {#common-uses-2}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Deux traces GPS suivent-elles le même parcours ?** Soit une piste cyclable enregistrée deux fois, la seconde dans
l'autre sens. Selon la distance de Hausdorff, il s'agit de la même ligne ; la distance de Fréchet, elle, détecte le
parcours inversé.

```mdtest-command dir=lib
echo '{pair:"same direction",a:{type:"LineString",coordinates:[[-71.25,46.81],[-71.23,46.82],[-71.21,46.83]]},b:{type:"LineString",coordinates:[[-71.2501,46.8101],[-71.2299,46.8201],[-71.2101,46.8299]]}}
{pair:"reversed",a:{type:"LineString",coordinates:[[-71.25,46.81],[-71.23,46.82],[-71.21,46.83]]},b:{type:"LineString",coordinates:[[-71.21,46.83],[-71.23,46.82],[-71.25,46.81]]}}' > ~/traces.sup
sh ../scripts/geo-frechet.sh ~/traces.sup ~/tr.bsup
super -s -c "values {pair, d:round(d * 1e4) / 1e4}" ~/tr.bsup
```
```mdtest-output
{pair:"same direction",d:0.0001}
{pair:"reversed",d:0.0447}
```

## Voir aussi {#see-also}

- [st_distance, st_dwithin](st_measures.md) : la plus courte distance, en mètres sur l'ellipsoïde
- [Distance sur la sphère et point le plus proche](st_closest.md) : `st_shortestline`
- PostGIS : [ST_HausdorffDistance](https://postgis.net/docs/ST_HausdorffDistance.html),
  [ST_FrechetDistance](https://postgis.net/docs/ST_FrechetDistance.html),
  [ST_MaxDistance](https://postgis.net/docs/ST_MaxDistance.html), [ST_LongestLine](https://postgis.net/docs/ST_LongestLine.html)
