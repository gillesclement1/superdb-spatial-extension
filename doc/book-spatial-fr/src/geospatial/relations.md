# Relations {#relations}

**Le problème.** Dans quelle municipalité se trouve cette adresse ? Quelles écoles se trouvent en zone inondable ?
Quelles municipalités partagent une frontière ? Chacune de ces questions porte sur le lien entre deux formes. Dans les
données ordinaires, deux lignes sont liées par une valeur qu'elles partagent, une clé. Dans les données spatiales, c'est leur emplacement qui
les lie, et la réponse découle d'un test sur leurs formes. Cette page construit ce test une idée à la fois ; la page
suivante montre comment il devient une jointure.

## Dedans, sur la frontière, dehors {#inside-on-the-boundary-outside}

Un polygone divise le plan en trois parties :
- son **intérieur**, la surface qu'il enferme ;
- sa **frontière**, formée des anneaux eux-mêmes : l'anneau extérieur et l'anneau de chaque trou ;
- son **extérieur**, tout le reste, trous compris.

Un point appartient à une seule de ces trois parties. La municipalité de Saint-Aimé compte un trou, une enclave qui
appartient à une autre municipalité. Un point situé dans cette enclave se trouve donc hors de Saint-Aimé, même si la
municipalité l'entoure :

![La municipalité de Saint-Aimé, ombrée, sa frontière tracée d'un trait épais : l'anneau extérieur et l'anneau d'un petit trou, une enclave. Trois points : A à l'intérieur, où st_contains et st_intersects sont vrais ; B sur l'anneau extérieur, où st_contains est faux et st_intersects vrai ; C dans le trou, où les deux sont faux](../images/maps/relations-saint-aime.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : généralisé par le serveur.</small>

Observez le point B, situé sur la frontière : les deux tests y donnent des réponses opposées. La frontière constitue
exactement ce qui les distingue.

## Des tests qui répondent vrai ou faux {#tests-that-answer-true-or-false}

Une fonction qui répond par vrai ou faux sur la relation entre deux formes s'appelle un *prédicat*. Le tableau suivant
traduit d'abord les principaux en mots simples :

| En mots simples | Prédicat | Sur la frontière |
|---|---|---|
| le point est à l'intérieur du polygone, et non sur sa frontière | `st_contains(polygon, point)`, ou `st_within(point, polygon)` | faux |
| le point est à l'intérieur ou sur la frontière | `st_covers(polygon, point)`, ou `st_coveredby(point, polygon)` | vrai |
| les deux formes partagent au moins un point | `st_intersects(a, b)` | vrai |
| les deux formes ne partagent aucun point | `st_disjoint(a, b)`, le contraire de `st_intersects` | faux |

Ces relations dépendent seulement de ce qui touche quoi, et non des distances : on les appelle des *relations
topologiques*. Reprenons un carré percé d'un trou, avec quatre points :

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

Le bon prédicat dépend de la question. Une école située à l'extrême bord d'une zone inondable est *couverte* par la
zone, mais n'y est pas *contenue*. Pour la plupart des questions de localisation, `st_intersects` (ou `st_covers`)
reste le choix le plus sûr : un point situé sur une frontière commune appartient alors aux deux polygones, plutôt qu'à
aucun.

Ces prédicats scalaires acceptent un point et un point, ou un point et un polygone (voir
[Les paires que prennent les prédicats](../getting-started/where-are-you.md#which-pairs-the-predicates-take)). Ils
tracent chaque arête en ligne droite en longitude et en latitude, et restent exacts sur une grille d'environ 1 cm
(voir [Précision](../super-sql/types.md#precision)).

## Deux polygones {#two-polygons}

Deux polygones peuvent se lier de plus de façons qu'un point et un polygone. Ils peuvent se *chevaucher*, c'est-à-dire
partager une surface tout en gardant chacun une surface propre ; l'un peut se trouver *dans* l'autre ; ils peuvent
aussi se *toucher*, c'est-à-dire se rencontrer seulement le long de leurs frontières, comme deux municipalités
voisines. Pour comparer deux couches entières de polygones, on se tourne vers les opérateurs qui traitent des flux de
lignes. [geo_relate](../super-sql/operators/geo_relate.md) répond à la question « se rencontrent-ils, et l'un est-il
dans l'autre ? », et [geo_de9im_staged](../super-sql/operators/geo_de9im.md) donne toutes les relations, sous forme de
la matrice présentée plus bas. Ces deux opérateurs lisent des jeux de données préparés dans une base de données
SuperDB (voir [Boîtes, index et jointures spatiales](boxes.md)).

Comparons Saint-Denis-sur-Richelieu aux formes qui l'entourent : un rectangle tracé à l'intérieur, un autre à cheval
sur sa limite, la rivière et les municipalités voisines.

![Saint-Denis-sur-Richelieu, ombrée, face aux formes qui l'entourent, chacune accompagnée de la matrice DE-9IM de la paire : le rectangle A, à l'intérieur, 2FF1FF212, est dans ; le rectangle B, à cheval sur sa limite, 212101212, chevauche ; la rivière, 212101212, chevauche ; deux voisines, FF2F11212, touchent ; quatre voisines la chevauchent par des languettes de 4 à 7 411 m² ; deux municipalités dont les boîtes se rencontrent sont disjointes](../images/maps/relations-richelieu.svg)

<small>Données : Découpages administratifs (SDA) et Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur. Rectangles tracés pour la figure.</small>

Remarquez que seules deux des six voisines *touchent* Saint-Denis. Les quatre autres la *chevauchent*, par des
languettes qui vont de quelques mètres carrés à moins d'un hectare : une fois généralisées, leurs limites communes ne
concordent plus exactement. Le prédicat reste exact, mais il répond d'après le dessin, et non d'après le terrain (voir
[Qualité des données](quality.md)). Pour savoir si deux municipalités sont voisines dans de telles données, acceptez
donc aussi une petite surface commune, mesurée avec
[geo_intersection_area](../super-sql/operators/geo_intersection_area.md), plutôt que de vous fier à `touches` seul.

## La matrice DE-9IM, pas à pas {#the-de-9im-matrix-step-by-step}

`st_contains` et `st_intersects` suffisent pour la plupart des travaux, et vous pouvez les employer sans lire ce qui
suit. Pour deux polygones, toutes les relations se lisent dans une petite table :

1. Chaque forme compte trois parties : intérieur, frontière, extérieur.
2. Prenez une partie de la première forme et une partie de la seconde, et demandez-vous ce qu'elles partagent.
3. Notez la réponse par sa dimension : `F` si elles ne partagent rien, `0` si elles partagent des points, `1` si elles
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
super -I geo-de9im.spq -s -c "
  values {matrix:'FF2F11212', touches:geo9_touches('FF2F11212'), overlaps:geo9_overlaps('FF2F11212'), intersects:geo9_intersects('FF2F11212')},
         {matrix:'212101212', touches:geo9_touches('212101212'), overlaps:geo9_overlaps('212101212'), intersects:geo9_intersects('212101212')}"
```
```mdtest-output
{matrix:"FF2F11212",touches:true,overlaps:false,intersects:true}
{matrix:"212101212",touches:false,overlaps:true,intersects:true}
```

La figure détaille, ligne par ligne, la matrice de deux carrés qui se chevauchent :

![Deux carrés a et b qui se chevauchent, et leur matrice DE-9IM 212101212 : des lignes pour l'intérieur, la frontière et l'extérieur de a, des colonnes pour ceux de b](../images/de9im.svg)

La page des [Prédicats DE-9IM](../super-sql/functions/geo9_predicates.md) cartographie les municipalités que chevauche
le Richelieu.

Voir aussi : [Prédicats](../super-sql/functions/st_predicates.md),
[geo_locate](../super-sql/operators/geo_locate.md) pour confronter une couche de points à une couche de polygones,
[Situer et mettre en relation](../super-sql/interroger/relations.md).

Suivant : [Boîtes, index et jointures spatiales](boxes.md).
