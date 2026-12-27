# Construire des géométries {#building-geometries}

**Le problème.**  Jusqu'ici, les questions testaient des formes qui existaient déjà.  Bien des questions demandent une
nouvelle forme : un point qui représente une municipalité sur une carte, la bande située à moins de 100 m d'une
rivière, la partie d'un parc qui se trouve dans chaque municipalité, la surface que couvre un ensemble d'écoles.  Cette
page nomme les constructions que le lecteur rencontre d'abord, et ce que chacune garantit.

## Un point qui représente un polygone {#a-point-that-stands-for-a-polygon}

Le *centroïde* d'un polygone est son point d'équilibre, la moyenne de sa surface.  Il se calcule facilement, et c'est
le choix habituel pour une étiquette ou pour une distance entre deux surfaces.  Il ne tombe pas toujours à
l'intérieur : pour une forme qui se courbe, un U ou une municipalité enroulée autour d'une voisine, le point
d'équilibre se trouve dans le creux.

![La municipalité de Westbury, enroulée autour d'une voisine : son centroïde, calculé par st_centroid, se trouve dans la voisine, hors de Westbury ; le point donné par geo_point_on_surface se trouve à l'intérieur](../images/maps/centroid-westbury.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur.</small>

Quand le point doit se trouver à l'intérieur, pour étiqueter la surface ou la joindre à une autre couche par position,
employez [geo_point_on_surface](../super-sql/operators/geo_point_on_surface.md), un opérateur sur un flux de lignes
`{pid, geometry}`, qui garantit un point à l'intérieur.  La même comparaison sur un U :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "(
  const u = {type:'Polygon', coordinates:[[[0.,0.],[3.,0.],[3.,3.],[2.,3.],[2.,1.],[1.,1.],[1.,3.],[0.,3.],[0.,0.]]]}
  values {pid:1, geometry:u}
  | geo_point_on_surface
  | values {centroid:st_centroid(u).coordinates, centroid_inside:st_contains(u, st_centroid(u)),
            point_on_surface:[x, y], inside:st_contains(u, st_point(x, y))} )"
```
```mdtest-output
{centroid:[1.5,1.3571428571428572],centroid_inside:false,point_on_surface:[0.5,2.],inside:true}
```

## Les lieux situés à une distance donnée {#the-places-within-a-distance}

Une *zone tampon* est l'ensemble des lieux situés à une distance donnée d'une géométrie : un disque autour d'un point,
une bande le long d'une rivière, un polygone agrandi (ou, avec une distance négative, rétréci) à sa bordure.  Elle
répond à « qu'est-ce qui se trouve à moins de 100 m de la rivière? » par un polygone qu'on peut ensuite mesurer,
dessiner ou superposer.  La distance est en mètres au sol ; l'extension construit les zones tampons avec une opération
en plusieurs étapes, [geo_buffer](../super-sql/multi-step/geo_buffer.md), un script pilote qui exécute plusieurs
requêtes l'une après l'autre, et dont la page montre des bandes de 10 à 500 m le long de la rivière Saint-Charles.

Une zone tampon n'est pas nécessaire pour *sélectionner* ce qui se trouve à proximité : le prédicat
`st_dwithin(geometry, point, 100.0)` y répond directement, sans construire de forme (voir les écoles proches des zones
inondables de Maniwaki dans l'[étude de cas](case-study.md)).  Construisez la zone tampon quand la bande elle-même est
le résultat.

## Découper et combiner des surfaces {#cutting-and-combining-areas}

Deux couches de polygones, des aires protégées et des municipalités, se combinent de quatre façons, les opérations
ensemblistes de la géométrie, une *superposition* :
- **intersection** : les parties qui se trouvent dans les deux, chaque morceau avec les identifiants de ses deux
  parents (la partie protégée de chaque municipalité) ;
- **différence** : ce qui est dans la première et pas dans la seconde ;
- **union** : tout, avec les frontières communes dissoutes ;
- **différence symétrique** : ce qui est dans l'une, mais pas dans les deux.

Le résultat est une nouvelle couche de polygones, pas une réponse vrai ou faux.
[geo_overlay](../super-sql/multi-step/geo_overlay.md), une autre opération en plusieurs étapes, calcule les quatre ;
sa page cartographie les aires protégées de l'Estrie découpées par les limites municipales.  Quand seule la superficie
de chaque intersection est utile, pas sa forme, [geo_intersection_area](../super-sql/operators/geo_intersection_area.md)
la calcule sans construire les polygones.

## Des formes qui englobent {#shapes-that-enclose}

Deux formes résument l'étendue d'un ensemble de positions :
- l'**enveloppe**, la boîte englobante sous forme de polygone, alignée sur la longitude et la latitude
  ([st_envelope](../super-sql/functions/st_bbox.md#st_envelope)) ;
- l'**enveloppe convexe**, le plus petit polygone convexe qui contient toutes les positions, comme un élastique tendu
  autour d'elles ([st_convexhull](../super-sql/functions/st_hulls.md#st_convexhull)).

Sur cinq positions, l'enveloppe garde quatre coins où aucune position ne se trouve ; l'enveloppe convexe ne garde que
les positions de l'extérieur :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "(
  const pts = {type:'MultiPoint', coordinates:[[0.,0.],[4.,0.],[1.,1.],[2.,3.],[0.,2.]]}
  values {envelope:geo_untyped(st_envelope(pts)).coordinates, hull:geo_untyped(st_convexhull(pts)).coordinates} )"
```
```mdtest-output
{envelope:[[[0.,0.],[0.,3.],[4.,3.],[4.,0.],[0.,0.]]],hull:[[[0.,0.],[4.,0.],[2.,3.],[0.,2.],[0.,0.]]]}
```

Une enveloppe convexe couvre aussi les baies vides entre les positions ; une *enveloppe concave*
([geo_concavehull](../super-sql/multi-step/geo_concavehull.md)) les suit de plus près.

Voir aussi : [Enveloppes et formes englobantes](../super-sql/functions/st_hulls.md),
[geo_build](../super-sql/multi-step/geo_build.md) pour construire des polygones,
[st_centroid](../super-sql/functions/st_centroid.md).

Suivant : [Qualité des données](quality.md).
