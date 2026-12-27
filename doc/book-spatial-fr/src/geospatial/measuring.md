# Mesurer sur une Terre courbe {#measuring-on-a-curved-earth}

**Planaire ou géodésique.**  On peut calculer une distance ou une superficie de deux façons :
- *planaire* : les coordonnées sont prises comme x et y sur un plan, et la géométrie habituelle du plan s'applique ;
- *géodésique* : le calcul suit la surface courbe de l'ellipsoïde (WGS 84, la page précédente).

L'extension choisit d'après les coordonnées elles-mêmes : la longitude et la latitude sont mesurées de façon
géodésique, en mètres ; les coordonnées projetées, comme les mètres de la conique conforme de Lambert du Québec, sont
mesurées dans le plan (la règle, et sa limite, sont dans l'encadré
[système de référence de coordonnées](coordinates.md#which-system-is-a-geometry-in) de la page précédente).

Les tests de position sont une autre affaire : un point est-il dans un polygone, deux polygones se rencontrent-ils?
Ils sont planaires, même en longitude et en latitude : une arête de polygone est tracée en ligne droite entre ses deux
positions, comme sur la première carte de la page précédente.

> [!NOTE]
> Pour qui connaît PostGIS : les mesures sur la longitude et la latitude se comportent comme son type `geography`, et
> les tests de position comme son type `geometry` en SRID 4326.

## Distances {#distances}

La distance de Québec à Montréal, sur l'ellipsoïde et sur une sphère :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values {ellipsoid_km:round(st_distance(st_point(-71.21, 46.81), st_point(-73.57, 45.50))) / 1000,
          sphere_km:round(st_distancesphere(st_point(-71.21, 46.81), st_point(-73.57, 45.50))) / 1000,
          geodesic_km:round(geo_geodesic(-71.21, 46.81, -73.57, 45.50)) / 1000}"
```
```mdtest-output
{ellipsoid_km:233.299,sphere_km:232.926,geodesic_km:233.299}
```

`st_distance` et `geo_geodesic` donnent la géodésique sur l'ellipsoïde (formule de Vincenty) ; `st_distancesphere`
emploie une sphère, plus simple, et donne ici 0,2 % de moins.

D'un point à une ligne ou à un polygone, `st_distance` va jusqu'au point le plus proche des arêtes, et donne 0 à
l'intérieur d'un polygone.  Chaque arête est prise comme le segment droit entre ses extrémités en longitude et en
latitude (les mêmes arêtes que pour les tests de position), puis la distance au point le plus proche est mesurée sur
l'ellipsoïde.  Une arête qui suivrait plutôt la géodésique donnerait une distance à 0,03 % près sur les arêtes
ordinaires, et jusqu'à 0,8 % d'écart sur des arêtes de dizaines de kilomètres dans le Nord (voir
[st_distance](../super-sql/functions/st_measures.md#st_distance)).  Deux lignes ou deux polygones donnent une erreur.

Le chemin lui-même est une *géodésique*, la ligne la plus courte sur l'ellipsoïde.  Une carte ne la trace droite que
le long d'un méridien, ou presque dans une projection conçue pour la région :

![Deux cartes du sud du Québec, en conique conforme de Lambert du Québec et en Web Mercator, avec les centres des régions de Montréal, de la Côte-Nord et du Nord-du-Québec. De Montréal à la Côte-Nord, la géodésique et le segment droit de la carte de Lambert sont à 0,9 km près ; sur la carte de Mercator, le segment droit passe à 13 km de la géodésique, montrée dans un médaillon. Vers le Nord-du-Québec, presque plein nord, les deux segments suivent la géodésique](../images/maps/geodesic-montreal-regions.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : généralisé par le serveur et aligné sur une grille de 500 m en conique conforme de Lambert du Québec.</small>

De Montréal à la Côte-Nord, le segment droit de Web Mercator, une ligne de cap constant, s'écarte de 13 km de la
géodésique ; celui de la conique conforme de Lambert du Québec reste à 0,9 km près.  Les longueurs mesurées sur les
cartes diffèrent bien plus que les chemins : 901 km sur la carte de Lambert, 1 363 km sur la carte de Mercator, pour
904 km au sol.  La requête est sur la page [Géodésie](../super-sql/functions/geo_geodesy.md#common-uses).

## Superficies {#areas}

La superficie d'un carré de 0,1 degré à 46,8° N, sur l'ellipsoïde et sur deux cartes :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_makeenvelope(-71.3, 46.8, -71.2, 46.9)
  | values {ellipsoid_km2:round(st_area(this) / 1e4) / 100, lambert_km2:round(st_area(st_transform(this, 4326, 32198)) / 1e4) / 100,
            mercator_km2:round(st_area(st_transform(this, 4326, 3857)) / 1e4) / 100}"
```
```mdtest-output
{ellipsoid_km2:84.79,lambert_km2:84.51,mercator_km2:181.19}
```

Sur l'ellipsoïde, `st_area` (et l'opérateur `geo_area`, pour des couches entières) additionne la superficie sous
chaque arête prise comme une géodésique (méthode de Karney).  Sur une carte, la superficie est planaire : la conique
conforme de Lambert du Québec donne ici 0,3 % de moins, Web Mercator plus du double, et davantage vers le nord (la
carte de la page précédente : le Nord-du-Québec 3,2 fois).

La règle : **mesurez en longitude et en latitude, sur l'ellipsoïde ; projetez pour dessiner, ou pour calculer dans un
plan** (les opérateurs de statistique prennent pour cela un code EPSG).

> [!IMPORTANT]
> **Hypothèse clé : les unités.**  L'unité d'un résultat découle des coordonnées de son entrée : en longitude et en
> latitude, des **mètres** et des **mètres carrés** sur l'ellipsoïde ; en coordonnées projetées, les **unités de la
> projection**, dans le plan (Web Mercator donne des mètres de carte, pas des mètres au sol) ; pour les fonctions qui
> travaillent sur les coordonnées elles-mêmes (boîtes, déplacements, grilles), des **degrés**.  Les angles sont en
> radians.  La page suivante donne l'unité de chaque fonction.

Voir aussi : [Géodésie](../super-sql/functions/geo_geodesy.md) (`geo_geodesic`, les superficies sous les arêtes),
[Mesures](../super-sql/functions/st_measures.md) (`st_area`, `st_length`, `st_distance`),
[geo_area](../super-sql/operators/geo_area.md),
[Distance sur la sphère et point le plus proche](../super-sql/functions/st_closest.md),
[Azimut et projection](../super-sql/functions/st_azimuth.md) ; planaire, géodésique et arête dans le
[Glossaire](../glossary.md#computation).

Suivant : [Comprendre les distances, les superficies et les unités](units.md), le résumé : quelle fonction, quel
système, quelle unité.
