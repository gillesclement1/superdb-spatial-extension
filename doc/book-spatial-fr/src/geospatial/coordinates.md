# Coordonnées et systèmes de référence {#coordinates-and-reference-systems}

**Une position, ce sont deux angles : la longitude, puis la latitude.**  La longitude est l'angle à l'est ou à l'ouest
de Greenwich, de -180 à 180 degrés ; la latitude, l'angle au nord ou au sud de l'équateur, de -90 à 90.  La ville de
Québec se trouve à environ 71,21° O, 46,81° N, ce qui s'écrit `[-71.21, 46.81]` : x est la longitude, y la latitude,
dans cet ordre, comme en GeoJSON (RFC 7946).  Beaucoup de cartes Web affichent l'ordre inverse, « 46.81, -71.21 » ;
lu ainsi, le point tombe en Antarctique, et rien n'échoue :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {right_km:round(st_distance(st_point(-71.21, 46.81), st_point(-73.57, 45.50)) / 1000),
          swapped_km:round(st_distance(st_point(46.81, -71.21), st_point(45.50, -73.57)) / 1000)}"
```
```mdtest-output
{right_km:233.,swapped_km:267.}
```

De Québec à Montréal, il y a 233 km ; avec les nombres inversés, la requête mesure deux points de l'Antarctique,
distants de 267 km.

> [!IMPORTANT]
> **Hypothèse clé : l'ordre des coordonnées.**  Une position s'écrit `[longitude, latitude]`, x puis y, en degrés.
> Rien ne le vérifie : des nombres inversés qui restent entre ±90 donnent encore une position valide, ailleurs sur
> la Terre.  Vérifiez l'ordre une fois, à l'entrée des données.

## Les degrés ne sont pas des mètres {#degrees-are-not-metres}

Un degré de latitude mesure environ 111 km partout.  Un degré de longitude rétrécit vers les pôles, selon le cosinus
de la latitude :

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

Une distance ou une superficie calculée sur la longitude et la latitude comme si c'étaient x et y en mètres est donc
fausse, et fausse d'un facteur différent à chaque latitude.  L'extension mesure plutôt en mètres sur un modèle de la
forme de la Terre (plus bas, et à la page suivante).

## Une carte plane d'une Terre courbe {#a-flat-map-of-a-curved-earth}

La Terre est courbe, mais une carte est plane.  Convertir des coordonnées géographiques en coordonnées planes de carte
introduit des déformations, et chaque projection préserve des propriétés différentes.  Trois idées, une à la fois :

- **La forme de la Terre.**  Pour calculer sur la longitude et la latitude, on modélise la Terre comme un
  *ellipsoïde* : une sphère légèrement aplatie aux pôles (d'environ 21 km sur 6 378).  Le GPS en emploie un, appelé
  **WGS 84**, et l'extension aussi.
- **Coordonnées géographiques et coordonnées projetées.**  La longitude et la latitude sont des coordonnées
  *géographiques* : deux angles sur l'ellipsoïde.  Une *projection* est une formule qui les transforme en coordonnées
  *projetées*, x et y en mètres sur un plan, comme le fait une carte papier.
- **Toute projection déforme quelque chose.**  Un plan ne peut garder à la fois toutes les propriétés d'une surface
  courbe.  Une projection garde les formes (les angles), mais gonfle les superficies vers les pôles ; une autre garde
  les superficies ou les distances presque justes, mais seulement dans la région pour laquelle elle a été conçue.

## Des noms pour les systèmes de référence : les codes EPSG {#names-for-reference-systems-epsg-codes}

Une coordonnée n'a de sens que dans un *système de référence* : géographique (quel ellipsoïde) ou projeté (quel
ellipsoïde, et quelle projection).  Chaque système porte un numéro dans le registre EPSG, son code EPSG.  Trois
comptent dans ce livre :
- **4326**, WGS 84 : la longitude et la latitude, le système du GPS et du GeoJSON ;
- **3857**, Web Mercator : le plan des tuiles de cartes Web ; il garde les formes, et ses mètres ne sont justes qu'à
  l'équateur ;
- **32198**, la conique conforme de Lambert du Québec : un plan en mètres conçu pour la province ; il garde les
  formes et, au Québec, ses superficies et ses distances restent à quelques pour cent près de celles du terrain (la
  carte ci-dessous) ; les fuseaux MTM et UTM en sont d'autres.

> [!NOTE]
> Les données officielles du Québec emploient NAD83(SCRS) (EPSG:4617), un système de référence à environ 1,5 m de
> WGS 84 au Québec.  L'extension traite les deux comme un seul.

## Les trois systèmes côte à côte {#the-three-systems-side-by-side}

Les mêmes régions administratives du Québec, dessinées dans chaque système, résument les idées ci-dessus.  À regarder :
les trois cercles ont tous un rayon de 200 km au sol ; tout changement de leur taille ou de leur forme sur une carte
est donc la déformation de cette carte.

![Trois cartes des régions administratives du Québec : la longitude et la latitude dessinées comme x et y, écrasées du nord au sud ; Web Mercator, étiré vers le nord, où un cercle de 200 km à 58° N est dessiné 3,56 fois trop grand ; la conique conforme de Lambert du Québec, où les trois cercles de 200 km gardent leur taille à 1,4 % près. Le Nord-du-Québec mesure 860 017 km² sur l'ellipsoïde, 852 080 km² en Lambert et 2 776 958 km² en Web Mercator](../images/maps/projections-regions-quebec.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : généralisé par le serveur et aligné sur une grille de 500 m en conique conforme de Lambert du Québec.</small>

La longitude et la latitude dessinées comme x et y élargissent les cercles de plus en plus vers le nord (un degré de
longitude y rétrécit, mais le dessin lui garde la même largeur) ; Web Mercator les garde ronds, mais les gonfle, de
3,56 fois à 58° N ; la conique conforme de Lambert du Québec les garde à 1,4 % près.  Les superficies suivent : le
Nord-du-Québec mesure 860 017 km² sur l'ellipsoïde, 852 080 km² sur la carte de Lambert et 2 776 958 km² sur la carte
de Mercator.  La requête et la méthode sont sur la page de
[st_transform](../super-sql/functions/st_transform.md#common-uses).

`st_transform` convertit une géométrie d'un système à un autre : l'endroit au sol reste le même, seuls ses nombres
changent.  Les deux codes sont ses arguments :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_transform(st_point(-71.21, 46.81), 4326, 32198), st_transform(st_point(-71.21, 46.81), 4326, 3857)
  | values {x:round(st_x(this)), y:round(st_y(this))}"
```
```mdtest-output
{x:-206469.,y:316634.}
{x:-7927061.,y:5911116.}
```

Le même point, en mètres de la conique conforme de Lambert du Québec, puis de Web Mercator.  Gardez les données en
longitude et en latitude, et projetez pour une carte ou pour un calcul dans un plan ; certains extraits de `data/` sont
enregistrés en Lambert du Québec, et les requêtes du livre les ramènent avec `st_transform(g, 32198, 4326)`.

## Dans quel système est une géométrie? {#which-system-is-a-geometry-in}

Les nombres d'une position ne disent pas dans quel système ils sont : `[-71.21, 46.81]` et `[-206469, 316634]` sont le
même endroit, en degrés et en mètres de la conique conforme de Lambert du Québec.  Il faut qu'une information extérieure
aux nombres le dise.

> [!IMPORTANT]
> **Hypothèse clé : le système de référence de coordonnées.**  Une géométrie de l'extension ne porte aucun système de
> référence, et `st_srid` répond toujours 4326.  L'extension décide comment lire une géométrie à partir de ses seuls
> nombres : si une coordonnée dépasse 360 en valeur absolue, la géométrie est tenue pour projetée et mesurée dans le
> plan, dans l'unité de ses coordonnées ; sinon, elle est tenue pour une longitude et une latitude en degrés, et
> mesurée sur l'ellipsoïde.  Des coordonnées projetées qui restent toutes sous 360 (un petit repère local en mètres,
> par exemple) sont donc lues comme des degrés, sans erreur.  Gardez les données en longitude et en latitude, ou dans
> une projection aux grandes coordonnées, et dites dans votre propre code dans quel système est une couche.

Deux points distants de 100 m, dans un petit repère local et en Lambert du Québec :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  values {local_frame_km:round(st_distance(st_point(0., 0.), st_point(100., 0.)) / 1000),
          lambert_m:st_distance(st_point(-206469., 316634.), st_point(-206369., 316634.))}"
```
```mdtest-output
{local_frame_km:11132.,lambert_m:100.}
```

Le repère local mesure 11 132 km, lu comme 100 degrés de longitude le long de l'équateur ; le Lambert du Québec, dont
les coordonnées dépassent 360, donne la bonne réponse.

`st_transform` fait confiance à son premier code de la même façon : un point en degrés donné à
`st_transform(g, 32198, 4326)` est lu comme situé à quelques mètres de l'origine de la conique conforme de Lambert du
Québec, et revient près de 44° N, 68,5° O, au large du Maine, sans erreur.  `st_setsrid` ne change rien : il renvoie
son entrée telle quelle, il ne peut donc ni déclarer ni convertir un système.

Voir aussi : [st_transform](../super-sql/functions/st_transform.md) et ses codes pris en charge ; position, SRID,
référentiel géodésique et projection dans le [Glossaire](../glossary.md#reference-systems-and-units).

Suivant : [Mesurer sur une Terre courbe](measuring.md).
