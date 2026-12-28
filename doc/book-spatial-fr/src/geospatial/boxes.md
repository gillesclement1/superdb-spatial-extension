# Rectangles englobants, index et jointures spatiales {#boxes-indexes-and-spatial-joins}

**Le problème.** Soit une couche de 300 000 adresses et une couche de 1 100 municipalités : dans quelle
municipalité se trouve chaque adresse ? Tester toutes les paires exigerait 330 millions de tests de point dans un
polygone, et chacun parcourt les arêtes d'un polygone. Pour ce type de problème, la solution habituelle en ingénierie des
données associe un index et une jointure sur des clés. Les données spatiales font appel aux deux mêmes outils, à une
différence près.

## Une jointure sur une relation, pas sur une clé {#a-join-on-a-relation-not-on-a-key}

| | Jointure sur clé | Jointure spatiale |
|---|---|---|
| Ce qui lie deux lignes | une valeur commune, un identifiant | une position : les deux formes sont liées dans l'espace |
| La condition | l'égalité : `a.code = b.code` | une relation : inclusion, intersection, distance inférieure à un seuil |
| Ce qui la rend rapide | une table de hachage, ou un index sur la clé | d'abord un test approximatif sur les rectangles englobants, puis le test exact sur les paires retenues |
| Une ligne sans correspondance | sa clé manque dans l'autre table | sa forme n'intersecte aucune forme de l'autre couche |

La jointure spatiale est une jointure ordinaire dotée d'un autre type de condition : « l'adresse se trouve dans la
municipalité », au lieu de « l'adresse porte le code de la municipalité ». La requête énonce toujours *ce qu'il faut*
mettre en relation ; toute la difficulté consiste à éviter de tester chaque paire.

## Filtrer par rectangle englobant, puis affiner {#filter-by-box-then-refine}

Le *rectangle englobant* d'une forme est le plus petit rectangle, en longitude et en latitude, qui la contient.
Quatre nombres le décrivent : `xmin`, `ymin`, `xmax`, `ymax`. Déterminer si un point se trouve dans un rectangle
englobant exige quatre comparaisons ; déterminer s'il se trouve dans un polygone exige de parcourir toutes les arêtes
de celui-ci. D'où les deux étapes de toute requête spatiale efficace :
1. **filtrer** : comparer les rectangles englobants, et rejeter toutes les paires dont les rectangles ne
   s'intersectent pas ;
2. **affiner** : appliquer le test exact aux paires restantes, les *candidates*.

Un rectangle englobant qui en intersecte un autre désigne une candidate, et non une réponse. Considérons une ville
en forme de U et trois points. Le point situé dans l'encoche du U se trouve dans le rectangle englobant, mais le test
exact le rejette. Le point situé à l'est de la ville est rejeté par le seul test du rectangle, et le test exact n'est
jamais exécuté pour lui :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "(
  const town = {type:'Polygon', coordinates:[[[-71.30,46.80],[-71.27,46.80],[-71.27,46.83],[-71.28,46.83],
               [-71.28,46.81],[-71.29,46.81],[-71.29,46.83],[-71.30,46.83],[-71.30,46.80]]]}
  const box = geo_bbox(town)
  values {name:'in the left arm', lon:-71.295, lat:46.825}, {name:'in the notch', lon:-71.285, lat:46.825},
         {name:'east of the town', lon:-71.25, lat:46.82}
  | values {name, lon, lat, in_box:lon >= box.xmin and lon <= box.xmax and lat >= box.ymin and lat <= box.ymax}
  | values {name, in_box, in_town:in_box ? st_intersects(town, st_point(lon, lat)) : false} )"
```
```mdtest-output
{name:"in the left arm",in_box:true,in_town:true}
{name:"in the notch",in_box:true,in_town:false}
{name:"east of the town",in_box:false,in_town:false}
```

Le recours à l'expression conditionnelle `? :` est déterminant. SuperDB évalue `and` sur des vecteurs entiers de lignes, en calculant les deux
côtés pour chaque ligne, alors qu'une expression conditionnelle n'évalue chaque branche que sur les lignes concernées (voir
[Joindre sur un prédicat spatial](../joins.md#first-improvement-the-boxes-in-the-condition)).

Sur des données réelles, le filtrage par rectangle englobant élimine l'essentiel des calculs. L'exemple suivant
recherche, autour de Sherbrooke, les municipalités qui intersectent un disque de 15 km :

![Carte des municipalités de l'Estrie autour de Sherbrooke et d'un disque de 15 km : quatre comparaisons suffisent à rejeter les 101 municipalités dont le rectangle englobant ne rencontre pas celui du disque ; les rectangles englobants de 18 municipalités le rencontrent ; parmi elles, 4 ne rencontrent pas le disque, et 14 le rencontrent](../images/maps/bbox-filter-estrie.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur.</small>

Sur 119 municipalités, 101 sont écartées au moyen de quatre comparaisons chacune. Le test exact n'est exécuté que
sur 18, dont 4 sont de fausses candidates : leurs rectangles englobants s'intersectent, mais pas leurs formes.

## Des rectangles englobants à un index {#from-boxes-to-an-index}

Dans une base de données comme PostGIS, les rectangles englobants alimentent un *index spatial*, une structure
arborescente de rectangles englobants maintenue à côté de la table ; le planificateur de requêtes la parcourt avant de
lire la moindre ligne. SuperDB n'offre ni une telle structure ni de planificateur de requêtes capable d'exploiter une
condition spatiale. L'extension conserve donc les deux étapes, mais les exprime au moyen des opérations que SuperDB
exécute efficacement :
- **le rectangle englobant comme donnée** : une géométrie peut porter son rectangle englobant, et les prédicats le
  lisent
  ([L'indexation spatiale à la manière de l'ADM](../spatial-indexing.md)) ;
- **l'index comme tables** : pour deux couches, une étape de préparation écrit les rectangles englobants, accompagnées de clés sur une
  grille, ainsi que les arêtes des polygones dans des tables ordinaires d'une base de données SuperDB, les *jeux de
  données préparés*. La jointure spatiale se ramène alors à des jointures sur des clés égales, que SuperDB exécute par
  hachage
  ([Joindre sur un prédicat spatial](../joins.md#the-superdb-way-an-index-made-of-tables-a-join-on-equal-keys)).

La relation reste logique : « l'adresse se trouve dans la municipalité ». Sa mise en œuvre repose sur des rectangles
englobants, des clés et des tables, et produit un ensemble de paires de clés, `{pid, fid}`, que l'on joint ensuite aux
attributs comme
dans tout modèle de données.

| Volume | Forme de requête |
|---|---|
| quelques points, quelques polygones | un prédicat scalaire dans `where` ou dans `ON`, précédé du test du rectangle englobant, sous forme d'expression conditionnelle |
| une couche comparée à un rectangle fixe | un filtre sur le rectangle englobant enregistré, appliqué à une couche triée par une clé spatiale |
| deux couches | préparer, puis situer ou mettre en relation : [geo_locate](../super-sql/operators/geo_locate.md) pour des points, [geo_relate](../super-sql/operators/geo_relate.md) ou [geo_de9im_staged](../super-sql/operators/geo_de9im.md) pour des polygones |

Voir aussi : [Filtrer par rectangle englobant, puis affiner](../super-sql/functions/st_bbox.md#filter-by-box-then-refine),
[st_expand](../super-sql/functions/st_bbox.md#st_expand) pour construire un rectangle autour d'un point, à une
distance donnée.

Suivant : [Construire des géométries](building.md).
