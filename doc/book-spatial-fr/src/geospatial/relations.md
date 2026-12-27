# Relations {#relations}

**Le problème.**  Quelle municipalité contient cette adresse?  Quelles écoles se trouvent en zone inondable?  Quelles
municipalités ont une frontière commune?  Chaque question demande comment deux formes sont liées.  Dans les données
ordinaires, deux lignes sont liées par une valeur qu'elles partagent, une clé ; ici, elles sont liées par l'endroit où
elles sont, et la réponse est un test sur leurs formes.  Cette page construit ce test une idée à la fois ; la page
suivante montre comment il devient une jointure.

## Dedans, sur la frontière, dehors {#inside-on-the-boundary-outside}

Un polygone divise le plan en trois parties :
- son **intérieur**, la surface au-dedans ;
- sa **frontière**, les anneaux eux-mêmes : l'anneau extérieur, et l'anneau de chaque trou ;
- son **extérieur**, tout le reste, trous compris.

Un point se trouve dans exactement une des trois.  La municipalité de Saint-Aimé a un trou, une enclave qui appartient
à une autre municipalité ; un point situé là est hors de Saint-Aimé, même si elle l'entoure :

![La municipalité de Saint-Aimé, ombrée, sa frontière tracée d'un trait épais : l'anneau extérieur et l'anneau d'un petit trou, une enclave. Trois points : A à l'intérieur, où st_contains et st_intersects sont vrais ; B sur l'anneau extérieur, où st_contains est faux et st_intersects vrai ; C dans le trou, où les deux sont faux](../images/maps/relations-saint-aime.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : généralisé par le serveur.</small>

À regarder : B se trouve sur la frontière, et les deux tests y divergent.  La différence entre eux, c'est exactement la
frontière.

## Des tests qui répondent vrai ou faux {#tests-that-answer-true-or-false}

Une fonction qui répond vrai ou faux sur la relation entre deux formes est un *prédicat*.  D'abord en mots simples :

| En mots simples | Prédicat | Sur la frontière |
|---|---|---|
| le point est à l'intérieur du polygone, pas sur sa frontière | `st_contains(polygon, point)`, ou `st_within(point, polygon)` | faux |
| le point est à l'intérieur ou sur la frontière | `st_covers(polygon, point)`, ou `st_coveredby(point, polygon)` | vrai |
| les deux partagent au moins un point | `st_intersects(a, b)` | vrai |
| les deux ne partagent aucun point | `st_disjoint(a, b)`, le contraire de `st_intersects` | faux |

Ces relations, qui ne dépendent que de ce qui touche quoi et non des distances, s'appellent des *relations
topologiques*.  Le même carré avec un trou, et quatre points :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "(
  const zone = {type:'Polygon', coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],
                                             [[-71.27,46.83],[-71.23,46.83],[-71.23,46.87],[-71.27,46.87],[-71.27,46.83]]]}
  values {name:'A, inside', p:st_point(-71.29, 46.85)}, {name:'B, on the boundary', p:st_point(-71.2, 46.85)},
         {name:'C, in the hole', p:st_point(-71.25, 46.85)}, {name:'D, outside', p:st_point(-71.1, 46.85)}
  | values {name, contains:st_contains(zone, p), covers:st_covers(zone, p), intersects:st_intersects(zone, p),
            disjoint:st_disjoint(zone, p)} )"
```
```mdtest-output
{name:"A, inside",contains:true,covers:true,intersects:true,disjoint:false}
{name:"B, on the boundary",contains:false,covers:true,intersects:true,disjoint:false}
{name:"C, in the hole",contains:false,covers:false,intersects:false,disjoint:true}
{name:"D, outside",contains:false,covers:false,intersects:false,disjoint:true}
```

Le choix dépend de la question : une école située à l'extrême bord d'une zone inondable est *couverte* par la zone,
mais pas *contenue* dans celle-ci.  Pour la plupart des questions sur des lieux, `st_intersects` (ou `st_covers`) est
le choix le plus sûr, car un point sur une frontière commune se trouve alors dans les deux polygones plutôt que dans
aucun.

Ces prédicats scalaires prennent un point et un point, ou un point et un polygone (voir
[Les paires que prennent les prédicats](../getting-started/where-are-you.md#which-pairs-the-predicates-take)).  Ils
tracent chaque arête en ligne droite en longitude et en latitude, et ils sont exacts sur une grille d'environ 1 cm
(voir [Précision](../super-sql/types.md#precision)).

## Deux polygones {#two-polygons}

Deux polygones peuvent être liés de plus de façons qu'un point et un polygone : ils peuvent se *chevaucher* (partager
une surface, chacun gardant une surface à lui), l'un peut être *dans* l'autre, ou ils peuvent se *toucher* (se
rencontrer seulement le long de leurs frontières, comme deux municipalités voisines).  Comparer deux couches entières
de polygones est le travail des opérateurs sur des flux de lignes : [geo_relate](../super-sql/operators/geo_relate.md)
répond à « se rencontrent-ils, et l'un est-il dans l'autre? », et
[geo_de9im_staged](../super-sql/operators/geo_de9im.md) donne toutes les relations, par la matrice ci-dessous.  Tous
deux lisent des jeux de données préparés dans une base de données SuperDB (voir
[Boîtes, index et jointures spatiales](boxes.md)).

Saint-Denis-sur-Richelieu face aux formes qui l'entourent : un rectangle tracé à l'intérieur, un autre tracé à cheval
sur sa limite, la rivière, et ses voisines.

![Saint-Denis-sur-Richelieu, ombrée, face aux formes qui l'entourent, chacune avec la matrice DE-9IM de la paire : le rectangle A, à l'intérieur, 2FF1FF212, est dans ; le rectangle B, à cheval sur sa limite, 212101212, chevauche ; la rivière, 212101212, chevauche ; deux voisines, FF2F11212, touchent ; quatre voisines la chevauchent par des languettes de 4 à 7 411 m² ; deux municipalités dont les boîtes se rencontrent sont disjointes](../images/maps/relations-richelieu.svg)

<small>Données : Découpages administratifs (SDA) et Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur. Rectangles tracés pour la figure.</small>

À regarder : seules deux des six voisines *touchent* Saint-Denis.  Les quatre autres la *chevauchent*, par des
languettes de quelques mètres carrés à moins d'un hectare : une fois généralisées, leurs limites communes ne
concordent plus exactement.  Le prédicat est exact ; il répond sur le dessin, pas sur le terrain (voir
[Qualité des données](quality.md)).  Pour demander « sont-elles voisines? » sur de telles données, acceptez aussi une
petite surface commune (mesurée avec [geo_intersection_area](../super-sql/operators/geo_intersection_area.md)),
plutôt que `touches` seul.

## La matrice DE-9IM, pas à pas {#the-de-9im-matrix-step-by-step}

`st_contains` et `st_intersects` suffisent pour la plupart des travaux, et on peut les employer sans ce qui suit.
Pour deux polygones, toutes les relations se lisent dans une petite table.

1. Chaque forme a ses trois parties : intérieur, frontière, extérieur.
2. Prenez une partie de la première forme et une partie de la seconde, et demandez ce qu'elles partagent.
3. La réponse est décrite par sa dimension : `F` si elles ne partagent rien, `0` si elles partagent des points, `1` si
   elles partagent une ligne, `2` si elles partagent une surface.
4. Trois parties contre trois parties donnent neuf réponses.
5. Écrites dans un ordre fixe (l'intérieur de la première contre l'intérieur, la frontière et l'extérieur de la
   seconde, puis sa frontière, puis son extérieur), elles forment une chaîne de neuf caractères : la *matrice DE-9IM*
   (*Dimensionally Extended 9-Intersection Model*).
6. Chaque prédicat est un motif sur cette chaîne.  *Touche*, pour deux polygones, veut dire que les intérieurs ne
   partagent rien (`F` en premier) alors que les frontières se rencontrent.

Deux municipalités voisines donnent `FF2F11212` : les intérieurs ne partagent rien, les frontières partagent une ligne
(`1`).  Deux carrés qui se chevauchent donnent `212101212` : les intérieurs partagent une surface (`2`).  Les fonctions
`geo9_*` lisent les motifs :

```mdtest-command dir=lib
super -I geo-de9im.spq -s -c "
  values {matrix:'FF2F11212', touches:geo9_touches('FF2F11212'), overlaps:geo9_overlaps('FF2F11212'), intersects:geo9_intersects('FF2F11212')},
         {matrix:'212101212', touches:geo9_touches('212101212'), overlaps:geo9_overlaps('212101212'), intersects:geo9_intersects('212101212')}"
```
```mdtest-output
{matrix:"FF2F11212",touches:true,overlaps:false,intersects:true}
{matrix:"212101212",touches:false,overlaps:true,intersects:true}
```

La matrice de deux carrés qui se chevauchent, ligne par ligne :

![Deux carrés a et b qui se chevauchent, et leur matrice DE-9IM 212101212 : des lignes pour l'intérieur, la frontière et l'extérieur de a, des colonnes pour ceux de b](../images/de9im.svg)

Les municipalités que chevauche le Richelieu sont cartographiées sur la page des
[Prédicats DE-9IM](../super-sql/functions/geo9_predicates.md).

Voir aussi : [Prédicats](../super-sql/functions/st_predicates.md),
[geo_locate](../super-sql/operators/geo_locate.md) pour une couche de points face à une couche de polygones,
[Situer et mettre en relation](../super-sql/interroger/relations.md).

Suivant : [Boîtes, index et jointures spatiales](boxes.md).
