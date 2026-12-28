# Comprendre les distances, les superficies et les unités {#understanding-distances-areas-and-units}

Les pages précédentes expliquent pourquoi une mesure dépend de la forme de la Terre et du système de coordonnées. Cette
page en présente la synthèse pratique : pour chaque question, elle indique la fonction à employer, le système dans
lequel cette fonction calcule, l'unité de sa réponse et les cas où cette réponse peut induire en erreur. Les pages de
référence donnent les détails.

## La règle en trois points {#the-rule-in-three-lines}

- **En longitude et en latitude**, les distances et les longueurs s'expriment en mètres et les superficies en mètres
  carrés, mesurés sur l'ellipsoïde WGS 84.
- **En coordonnées projetées** (dès qu'une coordonnée dépasse 360 en valeur absolue), les mêmes fonctions mesurent dans
  le plan, dans les unités de la projection : des mètres pour la conique conforme de Lambert du Québec et pour les
  fuseaux MTM et UTM (voir [Dans quel système est une géométrie ?](coordinates.md#which-system-is-a-geometry-in)).
- **Les fonctions qui opèrent sur les coordonnées elles-mêmes** (rectangles englobants, translations, grilles) reçoivent
  et renvoient des valeurs dans l'unité des coordonnées, soit des degrés pour la longitude et la latitude.

## Quelle fonction, quelle unité {#which-function-which-unit}

Le tableau suivant s'applique aux données en longitude et en latitude. En coordonnées projetées, les fonctions marquées
« sur l'ellipsoïde » ou « géodésique » calculent plutôt dans le plan, dans les unités de la projection. Deux
exceptions : `geo_knn` et `geo_intersection_area`. `geo_knn` refuse les coordonnées projetées par une erreur, tout comme
`geo_dbscan` et `geo_voronoi`. `geo_prepare_area`, qui prépare les couches de `geo_intersection_area`, les refuse
aussi, comme les autres opérateurs qui préparent une couche pour `geo_locate`, `geo_relate` et `geo_validate`.

| Question | À employer | Calcul | Unité de la réponse |
|---|---|---|---|
| Quelle distance sépare deux points ? | [st_distance](../super-sql/functions/st_measures.md#st_distance), [geo_geodesic](../super-sql/functions/geo_geodesy.md) | sur l'ellipsoïde (Vincenty) | mètres |
| La même distance, calculée plus rapidement sur une sphère | [st_distancesphere](../super-sql/functions/st_closest.md#st_distancesphere) | sur une sphère | mètres (0,2 % de moins entre Québec et Montréal) |
| À quelle distance d'une ligne ou d'un polygone un point se trouve-t-il ? | [st_distance](../super-sql/functions/st_measures.md#st_distance) | point le plus proche des arêtes, chaque arête étant traitée comme un segment droit en longitude et en latitude, puis géodésique jusqu'à ce point ; 0 à l'intérieur | mètres |
| La même distance, pour chaque point d'une couche par rapport aux polygones d'une autre couche | [geo_point_distance](../super-sql/operators/geo_measures.md#geo_point_distance) | point le plus proche cherché dans un plan local, puis géodésique jusqu'à ce point ; 0 à l'intérieur | mètres |
| Un point se trouve-t-il à moins d'une distance donnée ? | [st_dwithin](../super-sql/functions/st_measures.md#st_dwithin) | comme `st_distance` | la distance `d` s'exprime en mètres |
| Les points les plus proches | [geo_knn](../super-sql/operators/geo_knn.md) | géodésique ; longitude et latitude seulement | mètres |
| Quelle est la longueur d'une ligne ou d'un contour ? | [st_length](../super-sql/functions/st_measures.md), [st_perimeter](../super-sql/functions/st_measures.md) (trous compris) | sur l'ellipsoïde | mètres |
| Quelle est la superficie d'un polygone ? | [st_area](../super-sql/functions/st_measures.md), [geo_area](../super-sql/operators/geo_area.md) pour une couche | sur l'ellipsoïde (Karney) | mètres carrés (÷ 1e6 pour des km²) |
| Quelle part d'un polygone se trouve dans un autre ? | [geo_intersection_area](../super-sql/operators/geo_intersection_area.md) | sur l'ellipsoïde ; longitude et latitude seulement | mètres carrés |
| Dans quelle direction ? | [st_azimuth](../super-sql/functions/st_azimuth.md) | géodésique | radians, dans le sens horaire à partir du nord |
| La surface située à une distance donnée d'une forme | [geo_buffer](../super-sql/multi-step/geo_buffer.md) | construite en conique conforme de Lambert du Québec | la distance s'exprime en mètres au sol |
| Des décomptes par hexagone | [geo_hex_bin](../super-sql/operators/geo_hex.md) | grille en conique conforme de Lambert du Québec | la taille correspond à la superficie d'un hexagone, en km² |
| Le rectangle englobant d'une forme, éventuellement agrandi d'une marge | [st_envelope, st_expand](../super-sql/functions/st_bbox.md) | dans le plan des coordonnées | degrés |
| Translater, faire pivoter, aligner sur une grille | [st_translate, st_rotate, st_snaptogrid](../super-sql/functions/st_affine.md) | dans le plan des coordonnées | degrés (angles en radians, dans le sens antihoraire) |
| Simplifier une frontière | [geo_simplify](../super-sql/operators/geo_simplify.md) | dans le plan | tolérance en degrés, ou en mètres si on le précise à l'opérateur |
| Les opérateurs planaires de statistique spatiale | [Statistique spatiale](../super-sql/statistiques/intro.md) | dans le plan d'une projection désignée par son code EPSG | mètres ; les opérateurs refusent les codes en degrés et Web Mercator (3857) |

## Cas où la réponse peut induire en erreur {#when-the-answer-can-mislead}

**Un degré ne correspond pas à une distance fixe.** Une marge, une tolérance ou un déplacement exprimé en degrés
couvre plus de terrain du nord au sud que d'est en ouest, et de moins en moins d'est en ouest à mesure que la
latitude augmente. La requête suivante agrandit de 0,01 degré le rectangle englobant d'un point situé dans la ville de
Québec :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_expand(st_point(-71.21, 46.81), 0.01)
  | values {width_m:round(st_distance(st_point(st_xmin(this), 46.81), st_point(st_xmax(this), 46.81))),
            height_m:round(st_distance(st_point(-71.21, st_ymin(this)), st_point(-71.21, st_ymax(this))))}"
```
```mdtest-output
{width_m:1527.,height_m:2223.}
```

Le rectangle mesure 0,02 degré dans les deux sens, mais 1,5 km de large pour 2,2 km de haut. Pour une marge en mètres,
employez `st_dwithin`, ou projetez d'abord.

Autres sources d'erreur :
- **Les mètres de Web Mercator ne sont pas des mètres au sol.** Une distance ou une superficie mesurée sur des
  coordonnées EPSG:3857 est celle de la carte : à 46,8° N, une superficie y paraît plus de deux fois trop grande (voir
  [Mesurer sur une Terre courbe](measuring.md#areas)).
- **L'extension lit un petit repère local comme des degrés.** Elle mesure des coordonnées projetées qui restent toutes
  sous 360 comme une longitude et une latitude, sans signaler d'erreur (voir
  [Dans quel système est une géométrie ?](coordinates.md#which-system-is-a-geometry-in)).
- **Un polygone non valide produit une superficie fausse, sans erreur** (voir
  [Ce qui rend un polygone valide](adm-values.md#what-makes-a-polygon-valid)).
- **Deux mesures du « plus proche » peuvent différer légèrement.** `st_distance` et `geo_point_distance` cherchent le
  point le plus proche d'une arête par deux méthodes différentes (leurs pages chiffrent l'écart). `geo_voronoi` trace
  ses cellules d'après la distance en ligne droite en conique conforme de Lambert du Québec, alors que `geo_knn` mesure
  sur l'ellipsoïde. Près de la limite entre deux candidats, les deux opérateurs peuvent donc attribuer un point à des
  candidats différents.
- **Deux lignes ou deux polygones n'ont pas de distance scalaire.** `st_distance` mesure la distance entre un point et
  un point, une ligne ou un polygone ; entre deux lignes ou deux polygones, elle renvoie une erreur.

Voir aussi : [Mesurer sur une Terre courbe](measuring.md), [Mesures](../super-sql/functions/st_measures.md),
[Géodésie](../super-sql/functions/geo_geodesy.md), les unités dans le
[Glossaire](../glossary.md#reference-systems-and-units).

Suivant : [Les géométries comme valeurs de l'ADM](adm-values.md).
