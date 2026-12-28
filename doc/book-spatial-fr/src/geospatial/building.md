# Construire des géométries {#building-geometries}

**Le problème.** Les pages précédentes portaient sur des tests appliqués à des formes existantes. De nombreuses
questions exigent pourtant la construction d'une nouvelle forme : un point qui représente une municipalité sur une
carte, la zone située à moins de 100 m d'une rivière, la partie d'un parc qui se trouve dans chaque municipalité, la
surface couverte par un ensemble d'écoles. Cette page présente les constructions les plus courantes et les garanties
qu'offre chacune d'elles.

## Un point qui représente un polygone {#a-point-that-stands-for-a-polygon}

Le *centroïde* d'un polygone est son centre de gravité, c'est-à-dire la position moyenne des points de sa surface.
Simple à calculer, il sert habituellement à placer une étiquette ou à mesurer la distance entre deux surfaces. Il ne
se trouve toutefois pas toujours à l'intérieur du polygone : pour une forme concave, comme un U ou une municipalité
qui entoure en partie une municipalité voisine, le centre de gravité se situe dans la concavité.

![La municipalité de Westbury, enroulée autour d'une voisine : son centroïde, calculé par st_centroid, se trouve dans la voisine, hors de Westbury ; le point que donne geo_point_on_surface se trouve à l'intérieur](../images/maps/centroid-westbury.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur.</small>

Quand le point doit se trouver à l'intérieur, pour étiqueter la surface ou la joindre à une autre couche par position,
employez [geo_point_on_surface](../super-sql/operators/geo_point_on_surface.md). Cet opérateur traite un flux de lignes
`{pid, geometry}` et garantit un point intérieur. La comparaison suivante porte sur un polygone en forme de U :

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

Une *zone tampon* rassemble tous les lieux situés à une distance donnée d'une géométrie : un disque autour d'un point,
une bande de part et d'autre d'une rivière, un polygone agrandi (ou réduit, avec une distance négative). Elle répond
à la question « qu'est-ce qui se trouve à moins de 100 m de la rivière ? » par un polygone, que l'on peut ensuite
mesurer, dessiner ou superposer. La distance s'exprime en mètres au sol. L'extension construit les zones tampons par
une opération en plusieurs étapes, [geo_buffer](../super-sql/multi-step/geo_buffer.md) : un script de pilotage qui exécute
plusieurs requêtes successives. Sa page présente des zones tampons de 10 à 500 m le long de la rivière Saint-Charles.

Pour *sélectionner* ce qui se trouve à proximité, une zone tampon n'est pas nécessaire : le prédicat
`st_dwithin(geometry, point, 100.0)` répond directement, sans construire de forme (voir les écoles proches des zones
inondables de Maniwaki dans l'[étude de cas](case-study.md)). Réservez la zone tampon aux cas où la zone elle-même
constitue le résultat.

## Découper et combiner des surfaces {#cutting-and-combining-areas}

Deux couches de polygones, par exemple des aires protégées et des municipalités, se combinent de quatre façons. Ces
opérations ensemblistes de la géométrie forment une *superposition spatiale* :
- l'**intersection** conserve les parties communes aux deux couches, chaque fragment portant les identifiants de ses deux
  parents (la partie protégée de chaque municipalité) ;
- la **différence** conserve ce qui se trouve dans la première couche, mais pas dans la seconde ;
- l'**union** conserve l'ensemble, en dissolvant les frontières communes ;
- la **différence symétrique** conserve ce qui se trouve dans l'une ou l'autre couche, mais pas dans les deux.

Le résultat est une nouvelle couche de polygones, et non une réponse par vrai ou faux.
[geo_overlay](../super-sql/multi-step/geo_overlay.md), une autre opération en plusieurs étapes, calcule les quatre ;
sa page cartographie les aires protégées de l'Estrie découpées selon les limites municipales. Si seule la superficie
de chaque intersection vous intéresse, et non sa forme,
[geo_intersection_area](../super-sql/operators/geo_intersection_area.md) la calcule sans construire les polygones.

## Des formes qui englobent {#shapes-that-enclose}

Deux formes résument l'emprise d'un ensemble de positions :
- l'**enveloppe**, le rectangle englobant sous forme de polygone, alignée sur la longitude et la latitude
  ([st_envelope](../super-sql/functions/st_bbox.md#st_envelope)) ;
- l'**enveloppe convexe**, le plus petit polygone convexe qui contient toutes les positions, comme un élastique tendu
  autour d'elles ([st_convexhull](../super-sql/functions/st_hulls.md#st_convexhull)).

Sur cinq positions, l'enveloppe conserve quatre coins où ne se trouve aucune position, alors que l'enveloppe convexe ne
retient que les positions extérieures :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "(
  const pts = {type:'MultiPoint', coordinates:[[0.,0.],[4.,0.],[1.,1.],[2.,3.],[0.,2.]]}
  values {envelope:geo_untyped(st_envelope(pts)).coordinates, hull:geo_untyped(st_convexhull(pts)).coordinates} )"
```
```mdtest-output
{envelope:[[[0.,0.],[0.,3.],[4.,3.],[4.,0.],[0.,0.]]],hull:[[[0.,0.],[4.,0.],[2.,3.],[0.,2.],[0.,0.]]]}
```

Une enveloppe convexe recouvre aussi les concavités vides entre les positions ; une *enveloppe concave*
([geo_concavehull](../super-sql/multi-step/geo_concavehull.md)) suit leur contour de plus près.

Voir aussi : [Enveloppes et formes englobantes](../super-sql/functions/st_hulls.md),
[geo_build](../super-sql/multi-step/geo_build.md) pour construire des polygones,
[st_centroid](../super-sql/functions/st_centroid.md).

Suivant : [Qualité des données](quality.md).
