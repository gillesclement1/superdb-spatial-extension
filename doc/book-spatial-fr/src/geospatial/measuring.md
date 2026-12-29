# Mesurer sur une Terre courbe {#measuring-on-a-curved-earth}

**Planaire ou géodésique.** Il existe deux façons de calculer une distance ou une superficie :
- le calcul *planaire* traite les coordonnées comme des x et des y sur un plan, et applique la géométrie habituelle du
  plan ;
- le calcul *géodésique* suit la surface courbe de l'ellipsoïde (WGS 84, présenté à la page précédente).

L'extension détermine le mode de calcul d'après les coordonnées elles-mêmes. Elle
mesure la longitude et la latitude de façon géodésique, en mètres ; elle mesure dans le plan les coordonnées projetées,
comme les mètres de la conique conforme de Lambert du Québec. L'encadré [système de référence de
coordonnées](coordinates.md#which-system-is-a-geometry-in) de la page précédente expose cette règle et sa limite.

Les tests de position relèvent d'une autre logique : un point se trouve-t-il dans un polygone, deux polygones se
rencontrent-ils ? Ces tests restent planaires, même en longitude et en latitude : l'extension trace chaque arête de
polygone en ligne droite entre ses deux positions, comme sur la première carte de la page précédente.

> [!NOTE]
> Pour les utilisateurs de PostGIS : les mesures en longitude et en latitude se comportent comme celles de son type
> `geography`, et les tests de position comme ceux de son type `geometry` en SRID 4326.

## Distances {#distances}

La requête suivante mesure la distance de Québec à Montréal, sur l'ellipsoïde puis sur une sphère :

```mdtest-command dir=lib
super -s -c "import spatial
  values {ellipsoid_km:round(spatial.distance(spatial.point(-71.21, 46.81), spatial.point(-73.57, 45.50))) / 1000,
          sphere_km:round(spatial.distancesphere(spatial.point(-71.21, 46.81), spatial.point(-73.57, 45.50))) / 1000,
          geodesic_km:round(spatial.geodesic(-71.21, 46.81, -73.57, 45.50)) / 1000}"
```
```mdtest-output
{ellipsoid_km:233.299,sphere_km:232.926,geodesic_km:233.299}
```

`spatial.distance` et `spatial.geodesic` calculent la géodésique sur l'ellipsoïde (formule de Vincenty). `spatial.distancesphere`
utilise une sphère, un modèle plus simple, et obtient ici une valeur inférieure de 0,2 %.

Entre un point et une ligne ou un polygone, `spatial.distance` mesure la distance jusqu'au point le plus proche des arêtes,
et renvoie 0 si le point est à l'intérieur du polygone. La fonction traite chaque arête comme le segment droit qui
relie ses extrémités en longitude et en latitude (les mêmes arêtes que pour les tests de position), puis mesure sur
l'ellipsoïde la distance jusqu'au point le plus proche. Si l'arête suivait plutôt la géodésique, la distance
changerait de moins de 0,03 % sur des arêtes ordinaires, et de 0,8 % au plus sur des arêtes de plusieurs dizaines de
kilomètres dans le Nord (voir [spatial.distance](../super-sql/functions/st_measures.md#spatialdistance)). Entre deux lignes ou
deux polygones, la fonction renvoie une erreur.

Le chemin lui-même est une *géodésique*, la ligne la plus courte sur l'ellipsoïde. Une carte ne la trace en ligne
droite que le long d'un méridien, ou à peu près dans une projection conçue pour la région :

![Deux cartes du sud du Québec, en conique conforme de Lambert du Québec et en Web Mercator, avec les centres des régions de Montréal, de la Côte-Nord et du Nord-du-Québec. De Montréal à la Côte-Nord, la géodésique et le segment droit de la carte de Lambert s'écartent de 0,9 km au plus ; sur la carte de Mercator, le segment droit passe à 13 km de la géodésique, que montre un médaillon. Vers le Nord-du-Québec, presque plein nord, les deux segments suivent la géodésique](../images/maps/geodesic-montreal-regions.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : généralisé par le serveur et aligné sur une grille de 500 m en conique conforme de Lambert du Québec.</small>

De Montréal à la Côte-Nord, le segment droit de Web Mercator, une ligne de cap constant, s'écarte de 13 km de la
géodésique ; celui de la conique conforme de Lambert du Québec s'en écarte de 0,9 km au plus. Les longueurs mesurées
sur les cartes divergent bien davantage que les chemins : 901 km sur la carte de Lambert et 1 363 km sur celle de
Mercator, pour 904 km au sol. La page [Géodésie](../super-sql/functions/geo_geodesy.md#common-uses) donne la requête.

## Superficies {#areas}

La requête suivante calcule la superficie d'un carré de 0,1 degré de côté à 46,8° N, sur l'ellipsoïde puis sur deux
cartes :

```mdtest-command dir=lib
super -s -c "import spatial
  values spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)
  | values {ellipsoid_km2:round(spatial.area(this) / 1e4) / 100, lambert_km2:round(spatial.area(spatial.transform(this, 4326, 32198)) / 1e4) / 100,
            mercator_km2:round(spatial.area(spatial.transform(this, 4326, 3857)) / 1e4) / 100}"
```
```mdtest-output
{ellipsoid_km2:84.79,lambert_km2:84.51,mercator_km2:181.19}
```

Sur l'ellipsoïde, `spatial.area` (ou l'opérateur `spatial.areas`, pour des couches entières) additionne la superficie située
sous chaque arête, traitée comme une géodésique (méthode de Karney). Sur une carte, la superficie est planaire : la
conique conforme de Lambert du Québec donne ici une valeur inférieure de 0,3 %, et Web Mercator une valeur plus de deux
fois supérieure. L'écart de Mercator augmente vers le nord : sur la carte de la page précédente, il multiplie la
superficie du Nord-du-Québec par 3,2.

D'où la règle suivante : **mesurez en longitude et en latitude, sur l'ellipsoïde ; projetez pour dessiner ou pour
calculer dans un plan**. Les opérateurs de statistique acceptent un code EPSG à cette fin.

> [!IMPORTANT]
> **Hypothèse clé : les unités.** L'unité d'un résultat découle des coordonnées de l'entrée. En longitude et en
> latitude, on obtient des **mètres** et des **mètres carrés** mesurés sur l'ellipsoïde. En coordonnées projetées, on
> obtient les **unités de la projection**, mesurées dans le plan (Web Mercator donne des mètres de carte, et non des
> mètres au sol). Les fonctions qui opèrent sur les coordonnées elles-mêmes (rectangles englobants, translations,
> grilles) opèrent en **degrés**. Les angles s'expriment en radians. La page suivante donne l'unité de chaque fonction.

Voir aussi : [Géodésie](../super-sql/functions/geo_geodesy.md) (`spatial.geodesic`, les superficies sous les arêtes),
[Mesures](../super-sql/functions/st_measures.md) (`spatial.area`, `spatial.length`, `spatial.distance`),
[spatial.areas](../super-sql/operators/geo_area.md),
[Distance sur la sphère et point le plus proche](../super-sql/functions/st_closest.md),
[Azimut et projection](../super-sql/functions/st_azimuth.md) ; planaire, géodésique et arête dans le
[Glossaire](../glossary.md#computation).

Suivant : [Comprendre les distances, les superficies et les unités](units.md), la synthèse : quelle fonction, quel
système, quelle unité.
