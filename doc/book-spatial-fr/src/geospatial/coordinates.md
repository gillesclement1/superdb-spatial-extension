# Coordonnées et systèmes de référence {#coordinates-and-reference-systems}

**Une position se compose de deux angles : la longitude, puis la latitude.** La longitude mesure l'angle à l'est ou à
l'ouest de Greenwich, de -180 à 180 degrés ; la latitude, l'angle au nord ou au sud de l'équateur, de -90 à 90. La
ville de Québec se trouve à environ 71,21° O et 46,81° N, ce qui s'écrit `[-71.21, 46.81]` : x est la longitude et y la
latitude, dans cet ordre, comme en GeoJSON (RFC 7946). Beaucoup de cartes Web affichent l'ordre inverse,
« 46.81, -71.21 ». Interprété dans cet ordre, le point se trouve en Antarctique, et aucune erreur ne le signale :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {right_km:round(st_distance(st_point(-71.21, 46.81), st_point(-73.57, 45.50)) / 1000),
          swapped_km:round(st_distance(st_point(46.81, -71.21), st_point(45.50, -73.57)) / 1000)}"
```
```mdtest-output
{right_km:233.,swapped_km:267.}
```

Québec et Montréal sont à 233 km l'une de l'autre. Avec les nombres inversés, la requête mesure plutôt la distance
entre deux points de l'Antarctique, soit 267 km.

> [!IMPORTANT]
> **Hypothèse clé : l'ordre des coordonnées.** Une position s'écrit `[longitude, latitude]`, x puis y, en degrés.
> Cet ordre n'est pas vérifié : des nombres inversés qui restent entre -90 et 90 forment encore une position valide,
> ailleurs sur la Terre. Vérifiez l'ordre une fois pour toutes, à l'entrée des données.

## Les degrés ne sont pas des mètres {#degrees-are-not-metres}

Un degré de latitude mesure environ 111 km partout. Un degré de longitude, lui, rétrécit à l'approche des pôles,
proportionnellement au cosinus de la latitude :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values 46.0, 52.0, 58.0
  | values {lat:this, one_degree_of_longitude_km:round(geo_geodesic(-72.0, this, -71.0, this) / 100) / 10,
            one_degree_of_latitude_km:round(geo_geodesic(-72.0, this, -72.0, this + 1.0) / 100) / 10}"
```
```mdtest-output
{lat:46.,one_degree_of_longitude_km:77.5,one_degree_of_latitude_km:111.2}
{lat:52.,one_degree_of_longitude_km:68.7,one_degree_of_latitude_km:111.3}
{lat:58.,one_degree_of_longitude_km:59.1,one_degree_of_latitude_km:111.4}
```

Traiter la longitude et la latitude comme des x et des y en mètres fausse donc toute distance ou toute superficie, et
l'erreur varie d'une latitude à l'autre. C'est pourquoi l'extension effectue ses mesures en mètres, sur un
modèle de la forme de la Terre (voir plus bas et à la page suivante).

## Une carte plane d'une Terre courbe {#a-flat-map-of-a-curved-earth}

La Terre est courbe, mais une carte est plane. Convertir des coordonnées géographiques en coordonnées planes introduit
donc des déformations, et chaque projection préserve des propriétés différentes. Trois notions permettent de
comprendre ces déformations :

- **La forme de la Terre.** Pour calculer à partir de la longitude et de la latitude, on modélise la Terre par un
  *ellipsoïde* : une sphère légèrement aplatie aux pôles (d'environ 21 km sur 6 378). Le GPS utilise l'ellipsoïde
  **WGS 84**, et l'extension aussi.
- **Coordonnées géographiques et coordonnées projetées.** La longitude et la latitude sont des coordonnées
  *géographiques* : deux angles mesurés sur l'ellipsoïde. Une *projection* est une formule qui les convertit en
  coordonnées *projetées*, un x et un y en mètres sur un plan, comme sur une carte papier.
- **Toute projection déforme quelque chose.** Un plan ne peut conserver à la fois toutes les propriétés d'une surface
  courbe. Une projection conserve les formes (les angles), mais exagère les superficies à l'approche des pôles ; une
  autre conserve à peu près les superficies ou les distances, mais seulement dans la région pour laquelle on l'a conçue.

## Des noms pour les systèmes de référence : les codes EPSG {#names-for-reference-systems-epsg-codes}

Une coordonnée n'a de sens que dans un *système de référence* : géographique (on précise alors l'ellipsoïde) ou
projeté (l'ellipsoïde et la projection). Le registre EPSG attribue un numéro à chaque système, son code EPSG. Trois
codes reviennent dans ce livre :
- **4326**, WGS 84 : la longitude et la latitude, le système du GPS et du GeoJSON ;
- **3857**, Web Mercator : le plan des tuiles des cartes Web ; il conserve les formes, mais ses mètres ne sont exacts
  qu'à l'équateur ;
- **32198**, la conique conforme de Lambert du Québec : un plan en mètres conçu pour la province ; il conserve les
  formes et, au Québec, ses superficies et ses distances s'écartent de quelques pour cent au plus de celles du terrain
  (voir la carte ci-dessous). Les fuseaux MTM et UTM sont d'autres systèmes projetés du même type.

> [!NOTE]
> Les données officielles du Québec utilisent NAD83(SCRS) (EPSG:4617), un système de référence qui s'écarte d'environ
> 1,5 m de WGS 84 au Québec. L'extension traite les deux comme un seul système.

## Les trois systèmes côte à côte {#the-three-systems-side-by-side}

Les mêmes régions administratives du Québec, dessinées dans chacun des trois systèmes, illustrent les notions
précédentes. Un point de repère : les trois cercles ont tous un rayon de 200 km au sol. Toute variation de leur taille
ou de leur forme sur une carte révèle donc la déformation propre à cette carte.

![Trois cartes des régions administratives du Québec : la longitude et la latitude dessinées comme x et y, écrasées du nord au sud ; Web Mercator, étiré vers le nord, où un cercle de 200 km situé à 58° N paraît 3,56 fois trop grand ; la conique conforme de Lambert du Québec, où les trois cercles de 200 km gardent leur taille à 1,4 % près. Le Nord-du-Québec mesure 860 017 km² sur l'ellipsoïde, 852 080 km² en Lambert et 2 776 958 km² en Web Mercator](../images/maps/projections-regions-quebec.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : généralisé par le serveur et aligné sur une grille de 500 m en conique conforme de Lambert du Québec.</small>

Dessinées comme x et y, la longitude et la latitude élargissent les cercles d'autant plus qu'ils sont situés au
nord : un degré de longitude y rétrécit, mais le dessin lui conserve la même largeur. Web Mercator garde les cercles
ronds, mais les agrandit, jusqu'à 3,56 fois à 58° N. La conique conforme de Lambert du Québec conserve leur taille à
1,4 % près. Les superficies suivent la même logique : le Nord-du-Québec mesure 860 017 km² sur l'ellipsoïde,
852 080 km² sur la carte de Lambert et 2 776 958 km² sur la carte de Mercator. La page de
[st_transform](../super-sql/functions/st_transform.md#common-uses) présente la requête et la méthode.

`st_transform` convertit une géométrie d'un système à un autre : l'emplacement au sol reste le même ;
seules ses coordonnées changent. La fonction prend les deux codes en arguments :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_transform(st_point(-71.21, 46.81), 4326, 32198), st_transform(st_point(-71.21, 46.81), 4326, 3857)
  | values {x:round(st_x(this)), y:round(st_y(this))}"
```
```mdtest-output
{x:-206469.,y:316634.}
{x:-7927061.,y:5911116.}
```

On obtient le même point, exprimé en mètres de la conique conforme de Lambert du Québec, puis en mètres de Web
Mercator. Conservez vos données en longitude et en latitude, et ne les projetez que pour dessiner une carte ou pour
calculer dans un plan. Certains extraits de `data/` sont enregistrés en Lambert du Québec ; les requêtes du livre les
reconvertissent avec `st_transform(g, 32198, 4326)`.

## Dans quel système est une géométrie ? {#which-system-is-a-geometry-in}

Les nombres d'une position n'indiquent pas leur système : `[-71.21, 46.81]` et `[-206469, 316634]` désignent le même
endroit, l'un en degrés, l'autre en mètres de la conique conforme de Lambert du Québec. Seule une information
extérieure aux nombres permet de trancher.

> [!IMPORTANT]
> **Hypothèse clé : le système de référence de coordonnées.** Une géométrie de l'extension ne porte aucun système de
> référence, et `st_srid` renvoie toujours 4326. L'extension déduit l'interprétation d'une géométrie de ses
> seules coordonnées. Si une coordonnée dépasse 360 en valeur absolue, elle tient la géométrie pour projetée et la
> mesure dans le plan, dans l'unité de ses coordonnées. Sinon, elle la lit comme une longitude et une latitude en
> degrés, et la mesure sur l'ellipsoïde. Des coordonnées projetées qui restent toutes sous 360 (par exemple un petit
> repère local en mètres) sont donc lues comme des degrés, sans qu'aucune erreur ne soit signalée. Conservez vos données
> en longitude et en latitude, ou dans une projection aux grandes coordonnées, et indiquez dans votre propre code le
> système de chaque couche.

Prenons deux points distants de 100 m, d'abord dans un petit repère local, puis en Lambert du Québec :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {local_frame_km:round(st_distance(st_point(0., 0.), st_point(100., 0.)) / 1000),
          lambert_m:st_distance(st_point(-206469., 316634.), st_point(-206369., 316634.))}"
```
```mdtest-output
{local_frame_km:11132.,lambert_m:100.}
```

Le repère local donne 11 132 km, car l'extension lit ses coordonnées comme 100 degrés de longitude le long de
l'équateur. En Lambert du Québec, les coordonnées dépassent 360, et la réponse est juste.

`st_transform` se fie de la même façon à son premier code. Si on lui passe un point en degrés,
`st_transform(g, 32198, 4326)` situe ce point à quelques mètres de l'origine de la conique conforme de Lambert
du Québec et le renvoie près de 44° N, 68,5° O, au large du Maine, sans erreur. `st_setsrid` n'y change rien : la
fonction renvoie son entrée telle quelle et ne peut donc ni déclarer ni convertir un système.

Voir aussi : [st_transform](../super-sql/functions/st_transform.md) et les codes qu'elle prend en charge ; position,
SRID, référentiel géodésique et projection dans le [Glossaire](../glossary.md#reference-systems-and-units).

Suivant : [Mesurer sur une Terre courbe](measuring.md).
