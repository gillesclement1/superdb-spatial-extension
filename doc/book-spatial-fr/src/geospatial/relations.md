# Relations {#relations}

**Le problème.** Dans quelle municipalité se trouve cette adresse ? Quelles écoles se trouvent en zone inondable ?
Quelles municipalités partagent une frontière ? Chacune de ces questions porte sur le lien entre deux formes. Dans les
données ordinaires, deux lignes sont liées par une valeur qu'elles partagent, une clé. Dans les données spatiales,
c'est leur position relative qui les lie, et la réponse découle d'un test sur leurs formes. Cette page présente ce
test progressivement ; la page suivante montre comment il devient une jointure.

## Intérieur, frontière et extérieur {#inside-on-the-boundary-outside}

Un polygone divise le plan en trois parties :
- son **intérieur**, la surface qu'il enferme ;
- sa **frontière**, formée des anneaux eux-mêmes : l'anneau extérieur et l'anneau de chaque trou ;
- son **extérieur**, tout le reste, trous compris.

Un point appartient à une seule de ces trois parties. La municipalité de Saint-Aimé compte un trou, une enclave qui
appartient à une autre municipalité. Un point situé dans cette enclave se trouve donc hors de Saint-Aimé, même si la
municipalité l'entoure :

![La municipalité de Saint-Aimé, ombrée, sa frontière tracée d'un trait épais : l'anneau extérieur et l'anneau d'un petit trou, une enclave. Trois points : A à l'intérieur, où spatial.contains et spatial.intersects sont vrais ; B sur l'anneau extérieur, où spatial.contains est faux et spatial.intersects vrai ; C dans le trou, où les deux sont faux](../images/maps/relations-saint-aime.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : généralisé par le serveur.</small>

Au point B, situé sur la frontière, les deux tests donnent des réponses opposées. La frontière constitue
exactement ce qui les distingue.

## Les prédicats spatiaux {#tests-that-answer-true-or-false}

Une fonction qui renvoie vrai ou faux selon la relation entre deux formes s'appelle un *prédicat spatial*. Le tableau
suivant énonce le sens des principaux :

| Signification | Prédicat | Sur la frontière |
|---|---|---|
| le point est à l'intérieur du polygone, et non sur sa frontière | `spatial.contains(polygon, point)`, ou `spatial.within(point, polygon)` | faux |
| le point est à l'intérieur ou sur la frontière | `spatial.covers(polygon, point)`, ou `spatial.coveredby(point, polygon)` | vrai |
| les deux formes partagent au moins un point | `spatial.intersects(a, b)` | vrai |
| les deux formes ne partagent aucun point | `spatial.disjoint(a, b)`, le contraire de `spatial.intersects` | faux |

Ces relations ne dépendent que des contacts entre les formes, et non des distances : on les appelle des *relations
topologiques*. Soit un carré percé d'un trou, et quatre points :

```mdtest-command dir=lib
super -s -c "import spatial (
  const zone = {type:'Polygon', coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],
                                             [[-71.27,46.83],[-71.23,46.83],[-71.23,46.87],[-71.27,46.87],[-71.27,46.83]]]}
  values {name:'A, inside', p:spatial.point(-71.29, 46.85)}, {name:'B, on the boundary', p:spatial.point(-71.2, 46.85)},
         {name:'C, in the hole', p:spatial.point(-71.25, 46.85)}, {name:'D, outside', p:spatial.point(-71.1, 46.85)}
  | values {name, contains:spatial.contains(zone, p), covers:spatial.covers(zone, p), intersects:spatial.intersects(zone, p),
            disjoint:spatial.disjoint(zone, p)} )"
```
```mdtest-output
{name:"A, inside",contains:true,covers:true,intersects:true,disjoint:false}
{name:"B, on the boundary",contains:false,covers:true,intersects:true,disjoint:false}
{name:"C, in the hole",contains:false,covers:false,intersects:false,disjoint:true}
{name:"D, outside",contains:false,covers:false,intersects:false,disjoint:true}
```

Le choix du prédicat dépend de la question posée. Une école située à l'extrême bord d'une zone inondable est *couverte*
par la zone, mais n'y est pas *contenue*. Pour la plupart des questions de localisation, `spatial.intersects` (ou
`spatial.covers`) reste le choix le plus sûr : un point situé sur une frontière commune appartient alors aux deux polygones,
plutôt qu'à aucun.

Ces prédicats scalaires acceptent un point et un point, ou un point et un polygone (voir
[Les paires de géométries acceptées par les prédicats](../getting-started/where-are-you.md#which-pairs-the-predicates-take)).
Ils traitent chaque arête comme un segment droit en longitude et en latitude, et restent exacts sur une grille d'environ
1 cm (voir [Précision](../super-sql/types.md#precision)).

## Deux polygones {#two-polygons}

Deux polygones peuvent entretenir davantage de relations qu'un point et un polygone. Ils peuvent se *chevaucher*,
c'est-à-dire partager une surface tout en gardant chacun une surface propre ; l'un peut se trouver *dans* l'autre ; ils
peuvent aussi se *toucher*, c'est-à-dire se rencontrer seulement le long de leurs frontières, comme deux municipalités
voisines. Pour comparer deux couches entières de polygones, on recourt aux opérateurs de flux, qui traitent des flux de
lignes. [spatial.relate](../super-sql/operators/geo_relate.md) répond à la question « se rencontrent-ils, et l'un est-il
dans l'autre ? », et [spatial.de9im_staged](../super-sql/operators/geo_de9im.md) donne toutes les relations, sous forme de
la matrice présentée plus bas. Ces deux opérateurs lisent des jeux de données préparés dans une base de données
SuperDB (voir [Rectangles englobants, index et jointures spatiales](boxes.md)).

La figure suivante compare Saint-Denis-sur-Richelieu aux formes qui l'entourent : un rectangle tracé à l'intérieur,
un autre qui chevauche sa limite, la rivière et les municipalités voisines.

![Saint-Denis-sur-Richelieu, ombrée, face aux formes qui l'entourent, chacune accompagnée de la matrice DE-9IM de la paire : le rectangle A, à l'intérieur, 2FF1FF212, est dans ; le rectangle B, à cheval sur sa limite, 212101212, chevauche ; la rivière, 212101212, chevauche ; deux voisines, FF2F11212, touchent ; quatre voisines la chevauchent par des languettes de 4 à 7 411 m² ; deux municipalités dont les rectangles englobants se rencontrent sont disjointes](../images/maps/relations-richelieu.svg)

<small>Données : Découpages administratifs (SDA) et Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur. Rectangles tracés pour la figure.</small>

Seules deux des six voisines *touchent* Saint-Denis. Les quatre autres la *chevauchent*, par des languettes qui vont de
quelques mètres carrés à moins d'un hectare : une fois généralisées, leurs limites communes ne concordent plus
exactement. Le prédicat reste exact, mais il s'applique à la représentation, et non au terrain (voir
[Qualité des données](quality.md)). Pour savoir si deux municipalités sont voisines dans de telles données, acceptez
donc aussi une petite surface commune, mesurée avec
[spatial.intersection_area](../super-sql/operators/geo_intersection_area.md), plutôt que de vous fier à `touches` seul.

## La matrice DE-9IM, pas à pas {#the-de-9im-matrix-step-by-step}

`spatial.contains` et `spatial.intersects` suffisent à la plupart des traitements ; il n'est pas nécessaire de lire cette section
pour les employer. Pour deux polygones, l'ensemble des relations se lit dans un tableau de neuf cases :

1. Chaque forme compte trois parties : intérieur, frontière, extérieur.
2. On confronte une partie de la première forme à une partie de la seconde, et l'on détermine ce qu'elles partagent.
3. On note la réponse par sa dimension : `F` si elles ne partagent rien, `0` si elles partagent des points, `1` si elles
   partagent une ligne, `2` si elles partagent une surface.
4. Trois parties confrontées à trois parties donnent neuf réponses.
5. Écrites dans un ordre fixe (l'intérieur de la première forme face à l'intérieur, à la frontière puis à l'extérieur
   de la seconde, puis sa frontière, puis son extérieur), elles forment une chaîne de neuf caractères : la *matrice
   DE-9IM* (*Dimensionally Extended 9-Intersection Model*).
6. Chaque prédicat correspond à un motif sur cette chaîne. Pour deux polygones, *touche* signifie que les intérieurs
   ne partagent rien (`F` en premier), mais que les frontières se rencontrent.

Deux municipalités voisines donnent `FF2F11212` : leurs intérieurs ne partagent rien, et leurs frontières partagent une
ligne (`1`). Deux carrés qui se chevauchent donnent `212101212` : leurs intérieurs partagent une surface (`2`). Les
fonctions `geo9_*` reconnaissent ces motifs :

```mdtest-command dir=lib
super -s -c "import spatial
  values {matrix:'FF2F11212', touches:spatial.im_touches('FF2F11212'), overlaps:spatial.im_overlaps('FF2F11212'), intersects:spatial.im_intersects('FF2F11212')},
         {matrix:'212101212', touches:spatial.im_touches('212101212'), overlaps:spatial.im_overlaps('212101212'), intersects:spatial.im_intersects('212101212')}"
```
```mdtest-output
{matrix:"FF2F11212",touches:true,overlaps:false,intersects:true}
{matrix:"212101212",touches:false,overlaps:true,intersects:true}
```

La figure détaille, ligne par ligne, la matrice de deux carrés qui se chevauchent :

![Deux carrés a et b qui se chevauchent, et leur matrice DE-9IM 212101212 : des lignes pour l'intérieur, la frontière et l'extérieur de a, des colonnes pour ceux de b](../images/de9im.svg)

La page des [Prédicats DE-9IM](../super-sql/functions/geo9_predicates.md) présente une carte des municipalités que
chevauche la rivière Richelieu.

Voir aussi : [Prédicats](../super-sql/functions/st_predicates.md),
[spatial.locate](../super-sql/operators/geo_locate.md) pour confronter une couche de points à une couche de polygones,
[Situer et mettre en relation](../super-sql/interroger/relations.md).

Suivant : [Rectangles englobants, index et jointures spatiales](boxes.md).
