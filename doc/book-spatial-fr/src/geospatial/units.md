# Comprendre les distances, les superficies et les unités {#understanding-distances-areas-and-units}

Les pages précédentes expliquent pourquoi une mesure dépend de la forme de la Terre et du système des coordonnées.
Cette page en est le résumé pratique : pour chaque question, quelle fonction employer, dans quel système elle calcule,
dans quelle unité elle répond, et quand la réponse peut tromper.  Les pages de référence donnent les détails.

## La règle en trois lignes {#the-rule-in-three-lines}

- **En longitude et en latitude**, les distances et les longueurs sont en mètres et les superficies en mètres carrés,
  mesurées sur l'ellipsoïde WGS 84.
- **En coordonnées projetées** (une coordonnée au-delà de 360 en valeur absolue), les mêmes fonctions mesurent dans le
  plan, dans les unités de la projection : des mètres pour la conique conforme de Lambert du Québec, les fuseaux MTM et
  UTM (voir [Dans quel système est une géométrie?](coordinates.md#which-system-is-a-geometry-in)).
- **Les fonctions qui travaillent sur les coordonnées elles-mêmes** (boîtes, déplacements, grilles) prennent et
  renvoient les unités des coordonnées : des degrés pour la longitude et la latitude.

## Quelle fonction, quelle unité {#which-function-which-unit}

Pour des données en longitude et en latitude.  En coordonnées projetées, les lignes qui disent « sur l'ellipsoïde » ou
« géodésique » sont plutôt calculées dans le plan, dans les unités de la projection, sauf `geo_knn` et
`geo_intersection_area` : `geo_knn` (comme `geo_dbscan` et `geo_voronoi`) refuse les coordonnées projetées avec une
erreur, et `geo_prepare_area` aussi, qui prépare les couches de `geo_intersection_area` (comme les autres opérateurs
qui préparent une couche, pour `geo_locate`, `geo_relate` et `geo_validate`).

| Question | Employer | Calcul | Unité de la réponse |
|---|---|---|---|
| Quelle distance sépare deux points? | [st_distance](../super-sql/functions/st_measures.md#st_distance), [geo_geodesic](../super-sql/functions/geo_geodesy.md) | sur l'ellipsoïde (Vincenty) | mètres |
| La même, rapidement, sur une sphère | [st_distancesphere](../super-sql/functions/st_closest.md#st_distancesphere) | sur une sphère | mètres (0,2 % de moins entre Québec et Montréal) |
| À quelle distance un point est-il d'une ligne ou d'un polygone? | [st_distance](../super-sql/functions/st_measures.md#st_distance) | point le plus proche des arêtes, chaque arête droite en longitude et en latitude ; géodésique jusqu'à lui ; 0 à l'intérieur | mètres |
| La même, pour chaque point d'une couche face aux polygones d'une autre | [geo_point_distance](../super-sql/operators/geo_measures.md#geo_point_distance) | point le plus proche trouvé dans un plan local, géodésique jusqu'à lui ; 0 à l'intérieur | mètres |
| Un point est-il à moins d'une distance donnée? | [st_dwithin](../super-sql/functions/st_measures.md#st_dwithin) | comme `st_distance` | la distance `d` est en mètres |
| Les points les plus proches | [geo_knn](../super-sql/operators/geo_knn.md) | géodésique ; longitude et latitude seulement | mètres |
| Quelle est la longueur d'une ligne, d'un contour? | [st_length](../super-sql/functions/st_measures.md), [st_perimeter](../super-sql/functions/st_measures.md) (trous compris) | sur l'ellipsoïde | mètres |
| Quelle est la superficie d'un polygone? | [st_area](../super-sql/functions/st_measures.md), [geo_area](../super-sql/operators/geo_area.md) pour une couche | sur l'ellipsoïde (Karney) | mètres carrés (÷ 1e6 pour des km²) |
| Quelle part d'un polygone se trouve dans un autre? | [geo_intersection_area](../super-sql/operators/geo_intersection_area.md) | sur l'ellipsoïde ; longitude et latitude seulement | mètres carrés |
| Dans quelle direction? | [st_azimuth](../super-sql/functions/st_azimuth.md) | géodésique | radians, dans le sens horaire depuis le nord |
| La surface située à une distance donnée d'une forme | [geo_buffer](../super-sql/multi-step/geo_buffer.md) | construite en conique conforme de Lambert du Québec | la distance est en mètres au sol |
| Des décomptes par hexagone | [geo_hex_bin](../super-sql/operators/geo_hex.md) | grille en conique conforme de Lambert du Québec | la taille est la superficie d'un hexagone, en km² |
| Une boîte autour d'une forme, une boîte agrandie d'une marge | [st_envelope, st_expand](../super-sql/functions/st_bbox.md) | dans le plan des coordonnées | degrés |
| Déplacer, faire pivoter, aligner sur une grille | [st_translate, st_rotate, st_snaptogrid](../super-sql/functions/st_affine.md) | dans le plan des coordonnées | degrés (angles en radians, dans le sens antihoraire) |
| Simplifier une frontière | [geo_simplify](../super-sql/operators/geo_simplify.md) | dans le plan | la tolérance est en degrés, ou en mètres quand on l'indique à l'opérateur |
| Les opérateurs planaires de statistique spatiale | [Statistique spatiale](../super-sql/statistiques/intro.md) | dans le plan d'une projection donnée par son code EPSG | mètres ; les codes en degrés et Web Mercator (3857) sont refusés |

## Quand la réponse peut tromper {#when-the-answer-can-mislead}

**Un degré n'est pas une distance fixe.**  Une marge, une tolérance ou un déplacement donné en degrés couvre plus de
terrain du nord au sud que d'est en ouest, et de moins en moins d'est en ouest vers le nord.  Une boîte agrandie de
0,01 degré autour d'un point de la ville de Québec :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_expand(st_point(-71.21, 46.81), 0.01)
  | values {width_m:round(st_distance(st_point(st_xmin(this), 46.81), st_point(st_xmax(this), 46.81))),
            height_m:round(st_distance(st_point(-71.21, st_ymin(this)), st_point(-71.21, st_ymax(this))))}"
```
```mdtest-output
{width_m:1527.,height_m:2223.}
```

Les mêmes 0,02 degré de largeur et de hauteur : 1,5 km de large, 2,2 km de haut.  Pour une marge en mètres, employez
`st_dwithin`, ou projetez d'abord.

Autres pièges :
- **Les mètres de Web Mercator ne sont pas des mètres au sol.**  Une distance ou une superficie mesurée sur des
  coordonnées en EPSG:3857 est celle de la carte : à 46,8° N, une superficie sort plus de deux fois trop grande (voir
  [Mesurer sur une Terre courbe](measuring.md#areas)).
- **Un petit repère local est lu comme des degrés.**  Des coordonnées projetées qui restent toutes sous 360 sont
  mesurées comme une longitude et une latitude, sans erreur (voir
  [Dans quel système est une géométrie?](coordinates.md#which-system-is-a-geometry-in)).
- **Un polygone non valide donne une superficie fausse sans erreur** (voir
  [Ce qui rend un polygone valide](adm-values.md#what-makes-a-polygon-valid)).
- **Deux mesures du « plus proche » peuvent différer un peu.**  `st_distance` et `geo_point_distance` trouvent le
  point le plus proche d'une arête par deux méthodes (voir leurs pages pour l'écart) ; `geo_voronoi` dessine ses
  cellules selon la distance en ligne droite en conique conforme de Lambert du Québec, alors que `geo_knn` mesure sur
  l'ellipsoïde.  Près de la limite entre deux candidats, ils peuvent choisir différemment.
- **Deux lignes ou deux polygones n'ont pas de distance scalaire.**  `st_distance` prend un point face à un point, une
  ligne ou un polygone ; deux lignes ou deux polygones donnent une erreur.

Voir aussi : [Mesurer sur une Terre courbe](measuring.md), [Mesures](../super-sql/functions/st_measures.md),
[Géodésie](../super-sql/functions/geo_geodesy.md), les unités dans le
[Glossaire](../glossary.md#reference-systems-and-units).

Suivant : [Les géométries comme valeurs de l'ADM](adm-values.md).
