# spatial.transform {#spatialtransform}

*Fonction*

Conversion des coordonnées d'un système EPSG à un autre : les systèmes employés au Québec, et UTM

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le répertoire `lib/`.

**Rôle.** Une position peut s'exprimer dans plusieurs systèmes de référence de coordonnées : en longitude et
latitude, en degrés (EPSG:4326), ou en x et y, en mètres, sur une carte plane, c'est-à-dire dans une *projection*
(voir [Coordonnées et systèmes de référence](../../geospatial/coordinates.md)). `spatial.transform` exprime les mêmes
positions d'un système dans un autre, sans déplacer le lieu au sol. Elle sert à mesurer ou à calculer en mètres dans
un plan (les opérateurs de statistique spatiale exigent une projection), à harmoniser des données avec une couche
fournie dans une projection, ou à tracer une carte. Pour l'ensemble du Québec, la projection conique conforme de
Lambert du Québec (EPSG:32198) est recommandée ; pour un travail local, un fuseau MTM (3° de largeur) ou UTM (6° de
largeur), où les déformations de la carte plane sont les plus faibles.

**Exactitude.** `spatial.transform` convertit les positions d'une géométrie entre la longitude et la latitude, d'une part, et
les systèmes projetés employés au Québec ou les fuseaux de la projection de Mercator transverse universelle (UTM),
d'autre part. Elle ne prend en charge aucune autre projection et effectue tous ses calculs en SuperSQL, sans PROJ. Pour
les systèmes du Québec, elle concorde avec PROJ à quelques nanomètres près sur 15 000 points répartis sur le territoire
(le sud, la Gaspésie, les Îles-de-la-Madeleine, le Nunavik). La Mercator transverse emploie les séries de Krüger
jusqu'au sixième ordre (Karney 2011) ; la conique de Lambert et la Mercator, leurs formules fermées. Ces chiffres
mesurent la précision numérique du calcul, et non l'exactitude des positions, qui dépend du référentiel géodésique (voir
plus bas).

Pour UTM, la fonction a été comparée à PROJ sur 222 points répartis dans 60 fuseaux, au nord et au sud, jusqu'à 3° du
méridien central. Elle concorde à 0,12 mm près ; l'écart résiduel provient de ce que les séries emploient l'ellipsoïde
GRS 80, dont l'aplatissement diffère de 1e-11 de celui du WGS 84. Pour NAD83 et NAD83(SCRS), à partir de leurs propres
longitude et latitude, elle concorde à quelques nanomètres près. Comme PROJ, la fonction projette un point dans le
fuseau demandé, même s'il se trouve hors de ce fuseau (l'exactitude diminue loin du méridien central).

**Référentiel géodésique (limite actuelle).** La fonction n'applique aucun changement de référentiel. Comme dans
l'ensemble de la bibliothèque, elle traite les positions NAD83 et NAD83(SCRS) comme des positions WGS 84 ; les
projections elles-mêmes emploient l'ellipsoïde GRS 80, comme dans PROJ. À partir d'EPSG:4326, PROJ applique un
changement de référentiel géodésique. Sur les points testés au Québec, l'écart avec PROJ atteint donc au plus 1,5 m
environ : de 0,05 à 0,54 m vers la conique conforme de Lambert du Québec, et environ 1 m vers les fuseaux MTM du
NAD83(SCRS), selon la transformation que choisit PROJ. À partir d'EPSG:4269 ou 4617, `spatial.transform` donne le même
résultat que PROJ. Pour un travail exigeant une précision métrique, transformez d'abord le référentiel géodésique avec
un autre outil.

`spatial.transform` modifie les valeurs des coordonnées, et non le lieu : la géométrie reste identique au sol, exprimée
dans un autre système. Comme une valeur ne porte pas de SRID, les deux codes sont passés en arguments, et la fonction
considère le premier comme exact. Avec un code erroné, elle produit sans erreur un lieu plausible, mais situé ailleurs
(voir [Dans quel système est une géométrie ?](../../geospatial/coordinates.md#which-system-is-a-geometry-in)). Les
mesures et les tests de point dans un polygone acceptent aussi des coordonnées projetées et calculent alors dans le
plan. Les autres fonctions `st_` attendent une longitude et une latitude : reconvertissez d'abord une géométrie
projetée en degrés avec `spatial.transform(g, code, 4326)`.

| Fonction | Renvoie |
|---|---|
| [`spatial.transform`](#spatialtransform) | géométrie |

## Projections prises en charge {#supported-projections}

Le tableau suivant énumère les codes que `spatial.transform` prend actuellement en charge ; tout autre code produit
l'erreur « spatial.transform : unsupported EPSG code ». La fonction interprète EPSG:900913, l'ancien code de Web Mercator,
comme 3857.

**Évolutions envisagées.** D'autres projections seront ajoutées progressivement au cours des prochaines semaines, par
ordre de priorité. Pour en demander une, ouvrez un signalement (*issue*) dans le dépôt : <https://github.com/gillesclement1/superdb-spatial-extension/issues>.

| EPSG | Système | Projection |
|---|---|---|
| 4326, 4269, 4617 | WGS 84, NAD83, NAD83(SCRS) | longitude, latitude |
| 3857 | WGS 84 / Pseudo-Mercator | Mercator sur la sphère de rayon 6 378 137 |
| 32198, 6622 | NAD83 / Québec Lambert, NAD83(CSRS)v2 / Québec Lambert | conique conforme de Lambert, parallèles 60°N et 46°N, origine 44°N 68,5°O |
| 32183–32190 | NAD83 / fuseaux MTM 3–10 | Mercator transverse, k = 0,9999, fausse abscisse 304 800 m, méridiens centraux de 58,5°O à 79,5°O |
| 2945–2952 | NAD83(SCRS) / fuseaux MTM 3–10 | identique à la précédente |
| 32601–32660, 32701–32760 | WGS 84 / fuseaux UTM 1N–60N, 1S–60S | Mercator transverse, k = 0,9996, fausse abscisse 500 000 m, fausse ordonnée 10 000 000 m au sud, méridien central 6 × fuseau − 183° |
| 26901–26923 | NAD83 / fuseaux UTM 1N–23N | identique à la précédente |
| 3154–3157, 2955–2957, 3158–3160, 2958–2962, 3761 | NAD83(SCRS) / fuseaux UTM 7N–10N, 11N–13N, 14N–16N, 17N–21N, 22N | identique à la précédente |

## spatial.transform {#spatialtransform-1}

```
spatial.transform(g geometry, from int64, to int64) -> geometry
```

PostGIS : `ST_Transform(geom, from_proj, to_srid)`.

Convertit chaque position de `g` du système `from` au système `to`, en conservant l'altitude. Un code non pris en
charge produit une erreur.

Conversion vers la projection conique conforme de Lambert du Québec, puis retour en degrés :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 32198), spatial.transform(spatial.transform(spatial.point(-71.2, 46.8), 4326, 32198), 32198, 4326)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-205749.44240987583,315495.6098290887]}::spatial.Point
{coordinates:[-71.2,46.79999999999998]}::spatial.Point
```

L'aller-retour donne 46,79999999999998. L'écart de 2e-14 degré, soit quelques nanomètres, provient de l'arrondi de
l'arithmétique float64 ; il reste très inférieur à la grille de 1e-7 degré des prédicats spatiaux. Cet essai montre
que les deux sens de conversion concordent, et non que la position est exacte au mètre près, puisque la fonction
n'applique aucun changement de référentiel géodésique.

Projection vers les fuseaux UTM 19N (Québec) et 19S (Santiago, au Chili) :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 32619), spatial.transform(spatial.point(-70.5, -33.4), 4326, 32719)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[332123.17033558304,5.185289256364311e+06]}::spatial.Point
{coordinates:[360505.6198961836,6.303362288226267e+06]}::spatial.Point
```

Les deux points se trouvent à l'ouest du méridien central du fuseau 19 (69°O) : leurs abscisses sont donc inférieures
à 500 000 m. L'ordonnée de Santiago inclut la fausse ordonnée des fuseaux du sud : la ville se trouve à
10 000 000 − 6 303 362 = 3 696 638 m au sud de l'équateur.

Projection vers le fuseau MTM 7 (NAD83(SCRS)) et vers Web Mercator :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 2949), spatial.transform(spatial.point(-71.2, 46.8), 4326, 3857)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[251367.88759310008,5.184732669197864e+06]}::spatial.Point
{coordinates:[-7.925947744481078e+06,5.909489863677088e+06]}::spatial.Point
```

Les mètres de Web Mercator ne correspondent pas à des mètres au sol : à 46,8°N, les distances y sont dilatées d'un
facteur d'environ 1,46 (0,1° de longitude y vaut 11 132 m, contre 7 634 m au sol).

Largeur du carré des exemples le long de son côté sud, mesurée dans la projection conique conforme de Lambert du
Québec (en mètres) :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, 4326, 32198) | values round(this.coordinates[0][1][0] - this.coordinates[0][0][0])"
```
```mdtest-output
7617.
```

Ce calcul ne retient que la différence des abscisses. Or, à 71,2°O, soit à 2,7° du méridien central de la projection
de Lambert, le parallèle est incliné sur la grille (l'ordonnée varie de 293 m le long du côté). De plus, entre les
parallèles standards, le facteur d'échelle est inférieur à 1. Le côté mesure donc 7 622 m sur la grille, et 7 634 m
au sol (le `spatial.length` du côté en longitude et latitude). Pour obtenir des longueurs au sol, mesurez en longitude et
latitude.

Un code non pris en charge produit une erreur :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.transform(spatial.point(-71.2, 46.8), 4326, 2154)"
```
```mdtest-output
error({message:"spatial.transform: unsupported EPSG code (4326, 4269, 4617, 3857, 32198, 6622, MTM 32183-32190 and 2945-2952, UTM 32601-32660, 32701-32760, 26901-26923, 2955-2962, 3154-3160, 3761)",on:2154})
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

*La page [Coordonnées et systèmes de référence](../../geospatial/coordinates.md) présente la carte de cet exemple et
explique comment la lire.*

**Superficie d'une région sur l'ellipsoïde et sur deux cartes.** La requête mesure le Nord-du-Québec en longitude et
latitude, dans la projection conique conforme de Lambert du Québec, puis en Web Mercator. Les données proviennent de
l'extrait du répertoire `data/`, enregistré dans la projection conique conforme de Lambert du Québec :

```mdtest-command dir=lib
super -s -c "import spatial
  from '../../../../data/sda/regions.jsonl'
  | values {g:spatial.transform(geometry, 32198, 4326), lam:geometry}
  | where spatial.contains(g, spatial.point(-75.0, 52.0))
  | values {ellipsoid_km2:round(spatial.area(g) / 1e6), lambert_km2:round(spatial.area(lam) / 1e6), mercator_km2:round(spatial.area(spatial.transform(g, 4326, 3857)) / 1e6)}"
```
```mdtest-output
{ellipsoid_km2:860017.,lambert_km2:852080.,mercator_km2:2776958.}
```

Sur des coordonnées projetées (une coordonnée au-delà de 360), `spatial.area` calcule dans le plan, dans l'unité des
coordonnées, comme PostGIS avec le type `geometry`. La même fonction mesure donc la superficie sur l'ellipsoïde en
longitude et latitude, et sur la carte dans une projection. Sur la carte, les cercles sont des anneaux de 72 points
tracés à 200 km de leur centre (`spatial.project`).

Le script [`scripts/maps/projections-regions.sh`](../../scripts/maps/projections-regions.sh) produit la carte (`sh
doc/book-spatial/src/scripts/maps/projections-regions.sh data map.svg`, exécuté à la racine du dépôt), à partir de
l'extrait que [`scripts/maps/fetch.sh`](../../scripts/maps/fetch.sh) écrit dans `data/`.
