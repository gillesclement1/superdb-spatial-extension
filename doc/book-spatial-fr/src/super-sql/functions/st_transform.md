# st_transform {#st_transform}

*Fonction*

les coordonnées d'un code EPSG à un autre : les systèmes du Québec, et UTM

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le dossier `lib/`.

**À quoi elle sert.** Une position peut s'écrire dans plusieurs systèmes : en longitude et en latitude, en degrés
(EPSG:4326), ou en x et y, en mètres, sur une carte plane, c'est-à-dire une *projection* (voir
[Coordonnées et systèmes de référence](../../geospatial/coordinates.md)). `st_transform` récrit les mêmes positions
d'un système à l'autre, sans déplacer le lieu au sol. Employez-la pour mesurer ou calculer en mètres dans un plan (les
opérateurs de statistique exigent une projection), pour vous accorder à une couche livrée dans une projection, ou pour
tracer une carte. Pour l'ensemble du Québec, choisissez la conique conforme de Lambert du Québec (EPSG:32198) ; pour
un travail local, un fuseau MTM (3° de large) ou UTM (6° de large), où la carte plane déforme le moins.

**Exactitude.** `st_transform` convertit les positions d'une géométrie entre la longitude et la latitude, d'une part,
et les systèmes projetés employés au Québec ou les fuseaux de la projection de Mercator transverse universelle (UTM),
d'autre part. Elle ne connaît aucune autre projection et calcule entièrement en SuperSQL, sans PROJ. Pour les systèmes
du Québec, elle concorde avec PROJ à quelques nanomètres près sur 15 000 points répartis sur le territoire (le sud, la
Gaspésie, les Îles-de-la-Madeleine, le Nunavik). La Mercator transverse emploie les séries de Krüger jusqu'au sixième
ordre (Karney 2011) ; la conique de Lambert et la Mercator, leurs formules fermées. Ces chiffres mesurent la précision
numérique du calcul, et non l'exactitude des positions, qui dépend du référentiel géodésique (voir plus bas).

Pour UTM, nous avons comparé la fonction à PROJ sur 222 points répartis dans 60 fuseaux, au nord et au sud, jusqu'à 3°
du méridien central. Elle concorde à 0,12 mm près, car les séries emploient l'ellipsoïde GRS 80, dont l'aplatissement
diffère de 1e-11 de celui du WGS 84. Pour NAD83 et NAD83(SCRS), à partir de leurs propres longitude et latitude, elle
concorde à quelques nanomètres près. Comme PROJ, la fonction projette un point dans le fuseau demandé, même s'il se
trouve hors de ce fuseau (l'exactitude diminue loin du méridien central).

Référentiel géodésique : la fonction n'applique aucun changement de référentiel. Comme partout dans cette
bibliothèque, elle traite les positions NAD83 et NAD83(SCRS) comme des positions WGS 84 ; les projections elles-mêmes
emploient l'ellipsoïde GRS 80, comme dans PROJ. À partir d'EPSG:4326, PROJ applique un changement de référentiel
géodésique. Sur les points testés au Québec, l'écart avec PROJ atteint donc au plus 1,5 m environ : de 0,05 à 0,54 m
vers la conique conforme de Lambert du Québec, et environ 1 m vers les fuseaux MTM du NAD83(SCRS), selon la
transformation que choisit PROJ. À partir d'EPSG:4269 ou 4617, `st_transform` donne le même résultat que PROJ. Pour
un travail au mètre près, transformez d'abord le référentiel géodésique avec un autre outil.

`st_transform` change les nombres, et non le lieu : la géométrie reste la même au sol, écrite dans un autre système.
Comme une valeur ne porte pas de SRID, les deux codes sont passés en arguments, et la fonction fait confiance au
premier. Avec un mauvais code, elle produit sans erreur un lieu plausible, mais situé ailleurs (voir
[Dans quel système est une géométrie ?](../../geospatial/coordinates.md#which-system-is-a-geometry-in)). Les mesures
et les tests de point dans un polygone acceptent aussi des coordonnées projetées et calculent alors dans le plan. Les
autres fonctions `st_` attendent une longitude et une latitude : ramenez d'abord une géométrie projetée en degrés avec
`st_transform(g, code, 4326)`.

| Fonction | Renvoie |
|---|---|
| [`st_transform`](#st_transform) | géométrie |

## Projections prises en charge {#supported-projections}

Voici les codes que `st_transform` connaît aujourd'hui ; tout autre code produit l'erreur « st_transform :
unsupported EPSG code ». La fonction lit EPSG:900913, l'ancien code de Web Mercator, comme 3857.

D'autres projections s'ajouteront peu à peu au cours des prochaines semaines, par ordre de priorité. Pour en demander
une, ouvrez un signalement (*issue*) dans le dépôt : <https://github.com/gillesclement1/superdb-spatial-extension/issues>.

| EPSG | Système | Projection |
|---|---|---|
| 4326, 4269, 4617 | WGS 84, NAD83, NAD83(SCRS) | longitude, latitude |
| 3857 | WGS 84 / Pseudo-Mercator | Mercator sur la sphère de rayon 6 378 137 |
| 32198, 6622 | NAD83 / Québec Lambert, NAD83(CSRS)v2 / Québec Lambert | conique conforme de Lambert, parallèles 60°N et 46°N, origine 44°N 68,5°O |
| 32183–32190 | NAD83 / fuseaux MTM 3–10 | Mercator transverse, k = 0,9999, fausse abscisse 304 800 m, méridiens centraux de 58,5°O à 79,5°O |
| 2945–2952 | NAD83(SCRS) / fuseaux MTM 3–10 | la même |
| 32601–32660, 32701–32760 | WGS 84 / fuseaux UTM 1N–60N, 1S–60S | Mercator transverse, k = 0,9996, fausse abscisse 500 000 m, fausse ordonnée 10 000 000 m au sud, méridien central 6 × fuseau − 183° |
| 26901–26923 | NAD83 / fuseaux UTM 1N–23N | la même |
| 3154–3157, 2955–2957, 3158–3160, 2958–2962, 3761 | NAD83(SCRS) / fuseaux UTM 7N–10N, 11N–13N, 14N–16N, 17N–21N, 22N | la même |

## st_transform {#st_transform-1}

```
st_transform(g geometry, from int64, to int64) -> geometry
```

PostGIS : `ST_Transform(geom, from_proj, to_srid)`.

Convertit chaque position de `g` du système `from` au système `to`, en conservant l'altitude. Un code inconnu produit
une erreur.

Passons à la conique conforme de Lambert du Québec, puis revenons en degrés :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform(st_point(-71.2, 46.8), 4326, 32198), st_transform(st_transform(st_point(-71.2, 46.8), 4326, 32198), 32198, 4326)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-205749.44240987583,315495.6098290887]}::Point
{coordinates:[-71.2,46.79999999999998]}::Point
```

L'aller-retour donne 46,79999999999998. L'écart de 2e-14 degré, soit quelques nanomètres, vient de l'arrondi de
l'arithmétique float64 ; il reste bien en deçà de la grille de 1e-7 degré des prédicats. Cet essai montre que les deux
sens concordent, et non que la position est juste au mètre près, puisque la fonction n'applique aucun changement de
référentiel géodésique.

Projetons maintenant vers les fuseaux UTM 19N (Québec) et 19S (Santiago, au Chili) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform(st_point(-71.2, 46.8), 4326, 32619), st_transform(st_point(-70.5, -33.4), 4326, 32719)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[332123.17033558304,5.185289256364311e+06]}::Point
{coordinates:[360505.6198961836,6.303362288226267e+06]}::Point
```

Les deux points se trouvent à l'ouest du méridien central du fuseau 19 (69°O) : leurs abscisses sont donc inférieures
à 500 000 m. L'ordonnée de Santiago inclut la fausse ordonnée des fuseaux du sud : la ville se trouve à
10 000 000 − 6 303 362 = 3 696 638 m au sud de l'équateur.

Projetons ensuite vers le fuseau MTM 7 (NAD83(SCRS)) et vers Web Mercator :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform(st_point(-71.2, 46.8), 4326, 2949), st_transform(st_point(-71.2, 46.8), 4326, 3857)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[251367.88759310008,5.184732669197864e+06]}::Point
{coordinates:[-7.925947744481078e+06,5.909489863677088e+06]}::Point
```

Les mètres de Web Mercator ne sont pas des mètres au sol : à 46,8°N, ils étirent les distances d'un facteur
d'environ 1,46 (0,1° de longitude y vaut 11 132 m, contre 7 634 m au sol).

Mesurons, dans la conique conforme de Lambert du Québec, la largeur du carré des exemples le long de son côté sud
(en mètres) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, 4326, 32198) | values round(this.coordinates[0][1][0] - this.coordinates[0][0][0])"
```
```mdtest-output
7617.
```

Ce calcul ne retient que la différence des abscisses. Or, à 71,2°O, soit à 2,7° du méridien central de la projection
de Lambert, le parallèle est incliné sur la grille (l'ordonnée varie de 293 m le long du côté). De plus, entre les
parallèles standards, le facteur d'échelle est inférieur à 1. Le côté mesure donc 7 622 m sur la grille, et 7 634 m
au sol (le `st_length` du côté en longitude et en latitude). Pour obtenir des longueurs au sol, mesurez en longitude
et en latitude.

Un code inconnu produit une erreur :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_transform(st_point(-71.2, 46.8), 4326, 2154)"
```
```mdtest-output
error({message:"st_transform: unsupported EPSG code (4326, 4269, 4617, 3857, 32198, 6622, MTM 32183-32190 and 2945-2952, UTM 32601-32660, 32701-32760, 26901-26923, 2955-2962, 3154-3160, 3761)",on:2154})
```

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

*La page [Coordonnées et systèmes de référence](../../geospatial/coordinates.md) présente la carte de cet exemple et
explique comment la lire.*

**La superficie d'une région sur l'ellipsoïde et sur deux cartes.** Mesurons le Nord-du-Québec en longitude et en
latitude, dans la conique conforme de Lambert du Québec, puis dans Web Mercator. Les données proviennent de l'extrait
de `data/`, enregistré dans la conique conforme de Lambert du Québec :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '../../../../data/sda/regions.jsonl'
  | values {g:st_transform(geometry, 32198, 4326), lam:geometry}
  | where st_contains(g, st_point(-75.0, 52.0))
  | values {ellipsoid_km2:round(st_area(g) / 1e6), lambert_km2:round(st_area(lam) / 1e6), mercator_km2:round(st_area(st_transform(g, 4326, 3857)) / 1e6)}"
```
```mdtest-output
{ellipsoid_km2:860017.,lambert_km2:852080.,mercator_km2:2776958.}
```

Sur des coordonnées projetées (une coordonnée au-delà de 360), `st_area` calcule dans le plan, dans l'unité des
coordonnées, comme PostGIS avec le type `geometry`. La même fonction mesure donc l'ellipsoïde en longitude et en
latitude, et la carte dans une projection. Sur la carte, les cercles sont des anneaux de 72 points tracés à 200 km de
leur centre (`st_project`).

Le script [`scripts/maps/projections-regions.sh`](../../scripts/maps/projections-regions.sh) trace la carte (`sh
doc/book-spatial/src/scripts/maps/projections-regions.sh data map.svg` à la racine du dépôt), à partir de l'extrait que
[`scripts/maps/fetch.sh`](../../scripts/maps/fetch.sh) écrit dans `data/`.
