# Comparer deux géométries {#comparing-two-geometries}

*Fonctions*

la distance de Hausdorff, la distance de Fréchet, la plus grande distance et la plus longue ligne entre deux géométries

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-compare.spq`.  Les exemples
s'exécutent dans le répertoire `lib/`.  Calcul planaire, dans les unités des coordonnées (des degrés), comme PostGIS sur
`geometry` en EPSG:4326.  Ces fonctions comparent chaque sommet d'une géométrie à l'autre : O(n m) pour n et m positions,
pour des géométries d'au plus quelques milliers de positions chacune.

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

L'écart entre deux formes, au pire : la plus grande distance d'un sommet de l'une ou l'autre géométrie au tracé de l'autre
(la distance de Hausdorff discrète de GEOS ; un sommet à l'intérieur d'un polygone est mesuré jusqu'à ses anneaux, comme le
fait GEOS).  La forme densifiée, `ST_HausdorffDistance(a, b, densifyFrac)`, n'est pas offerte.  Comparée à GEOS sur
39 paires de polygones et de lignes : la même valeur.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values st_hausdorffdistance({type:'LineString',coordinates:[[0,0],[2,0]]}, {type:'LineString',coordinates:[[0,1],[1,2],[2,1]]})"
```
```mdtest-output
2.
```

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**De combien une rivière simplifiée s'écarte-t-elle de la rivière détaillée?**  Un tracé de 8 positions (comme au 1:20 000) contre un tracé de 3 (en degrés : multipliez par environ 111 km pour des mètres en latitude) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values round(st_hausdorffdistance({type:'LineString',coordinates:[[-71.37,46.86],[-71.35,46.852],[-71.33,46.84],[-71.31,46.836],[-71.29,46.83],[-71.27,46.823],[-71.25,46.82],[-71.22,46.82]]}, {type:'LineString',coordinates:[[-71.37,46.86],[-71.29,46.83],[-71.22,46.82]]}) * 1e6) / 1e6"
```
```mdtest-output
0.004682
```

Environ 0,005°, quelque 400 m : trop grossier pour un test « à moins de 100 m d'un cours d'eau ».  Comparez ainsi les versions d'une couche avant de choisir une échelle.

En mètres, projetez d'abord les deux géométries (`st_transform(g, 4326, 32198)`) : la carte de
[geo_simplify](../operators/geo_simplify.md#common-uses) mesure de cette façon la plus grande distance entre chaque
municipalité et son contour simplifié, à 100 m et à 500 m.

## st_maxdistance, st_longestline {#st_maxdistance-st_longestline}

```
st_maxdistance(a geometry, b geometry) -> float64
st_longestline(a geometry, b geometry) -> LineString
```

PostGIS : `ST_MaxDistance(a, b)`, `ST_LongestLine(a, b)`.

La plus grande distance entre un point de `a` et un point de `b` (toujours atteinte à des sommets), et la ligne entre ces
deux points, de `a` vers `b`.  Comparées à GEOS sur les mêmes 39 paires : à 7e-18 degré près.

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

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**La plus grande étendue d'un lac** : la plus longue ligne entre deux points de son contour (le lac Saint-Charles, tracé grossièrement) :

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

Deux marches, l'une le long des positions de `a` et l'autre le long de celles de `b`, toutes deux vers l'avant seulement,
un pas à la fois sur l'une, l'autre ou les deux : `d` est la plus courte laisse qui leur permet d'aller ensemble du début à
la fin.  Contrairement à la distance de Hausdorff, elle voit l'ordre des positions : une ligne et son inverse sont
séparées de toute leur longueur.  Les positions sont prises dans l'ordre, les anneaux et les parties les uns après les
autres, comme le fait GEOS.

**Méthode.**  La programmation dynamique d'Eiter et Mannila sur les n × m paires de positions.  SuperSQL n'a pas de boucle :
chaque ligne est un calcul de préfixe (une cellule est la précédente bornée entre deux valeurs, et des bornages composés
donnent un bornage), calculé en 12 passes de doublement, d'où des lignes d'au plus 4096 positions ; le script pilote fait
avancer chaque paire de 16 lignes par passe, jusqu'à ce que toutes aient fini (la géométrie qui a le moins de positions
donne les lignes).  Les distances sont au carré tout du long, la racine est prise à la fin.  Les longues lignes sont
lentes : deux lignes de 700 et 650
positions prennent environ 15 s.

Comparé à GEOS 3.15 (`geosop frechetDistance`), sur 44 paires (39 polygones et lignes, 5 marches de 40 à 700 positions) :
43 identiques.  Sur la dernière, GEOS donne 1,0648 et ce script 1,0473 ; une vérification de chaque chemin à cette
longueur de laisse en trouve un : 1,0473 est donc le minimum, et la valeur de GEOS y est trop grande (son implémentation,
depuis la 3.13, ne remplit qu'une partie de la matrice).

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

La paire 1 avance de sommet en sommet, et la laisse est fixée par (1 0) et (1 2), distants de 2 ; la paire 2 est une
ligne et son inverse, dont la distance de Hausdorff est 0.  La distance est discrète : elle dépend donc des sommets, et
pas seulement de la forme.  Sans le sommet (1 0), qui ne change pas la ligne a, la paire 1 donne √5 ≈ 2,236, comme GEOS.

### Usages courants {#common-uses-2}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

**Deux traces GPS suivent-elles le même parcours?**  Une piste cyclable enregistrée deux fois, la seconde dans l'autre sens : Hausdorff voit la même ligne, Fréchet la marche inversée.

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

- [st_distance, st_dwithin](st_measures.md), la plus courte distance, en mètres sur l'ellipsoïde
- [Distance sur la sphère et point le plus proche](st_closest.md), `st_shortestline`
- PostGIS [ST_HausdorffDistance](https://postgis.net/docs/ST_HausdorffDistance.html),
  [ST_FrechetDistance](https://postgis.net/docs/ST_FrechetDistance.html),
  [ST_MaxDistance](https://postgis.net/docs/ST_MaxDistance.html), [ST_LongestLine](https://postgis.net/docs/ST_LongestLine.html)
