# Boîtes, index et jointures spatiales {#boxes-indexes-and-spatial-joins}

**Le problème.**  Une couche de 300 000 adresses et une couche de 1 100 municipalités : quelle municipalité contient
chaque adresse?  Testé paire par paire, cela fait 330 millions de tests de point dans un polygone, chacun parcourant
les arêtes d'un polygone.  Un ingénieur de données connaît la réponse à ce genre de problème dans les données
ordinaires : un index, et une jointure sur des clés.  Les données spatiales demandent les deux mêmes choses, avec une
différence.

## Une jointure sur une relation, pas sur une clé {#a-join-on-a-relation-not-on-a-key}

| | Jointure sur clé | Jointure spatiale |
|---|---|---|
| Ce qui lie deux lignes | une valeur commune, un identifiant | une position : les deux formes sont liées dans l'espace |
| La condition | l'égalité : `a.code = b.code` | une relation : inclusion, intersection, distance sous un seuil |
| Ce qui la rend rapide | une table de hachage, ou un index sur la clé | d'abord un test grossier sur les boîtes, puis le test exact sur les survivants |
| Une ligne sans partenaire | sa clé manque dans l'autre table | sa forme ne rencontre aucune forme de l'autre couche |

La jointure spatiale est la jointure ordinaire avec un autre genre de condition : « l'adresse se trouve dans la
municipalité » au lieu de « l'adresse porte le code de la municipalité ».  La requête dit toujours *quoi* mettre en
relation ; le travail consiste à ne pas tester chaque paire.

## Filtrer par boîte, puis affiner {#filter-by-box-then-refine}

La *boîte englobante* d'une forme est le plus petit rectangle, en longitude et en latitude, qui la contient : quatre
nombres, `xmin`, `ymin`, `xmax`, `ymax`.  Savoir si un point est dans une boîte demande quatre comparaisons ; savoir
s'il est dans un polygone demande de parcourir toutes ses arêtes.  D'où les deux étapes de toute requête spatiale
rapide :
1. **filtrer** : comparer les boîtes, et rejeter toutes les paires dont les boîtes ne se rencontrent pas ;
2. **affiner** : faire le test exact sur les paires qui restent, les *candidates*.

Une boîte qui rencontre est une candidate, pas une réponse.  Une ville en forme de U et trois points : le point dans
l'encoche du U est dans la boîte, et le test exact le rejette ; le point à l'est de la ville est rejeté par la boîte
seule, et le test exact ne s'exécute jamais pour lui :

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

La condition `? :` compte : SuperDB évalue `and` sur des vecteurs entiers de lignes, les deux côtés sur chaque ligne,
alors qu'une condition n'exécute chaque branche que sur les lignes qui la prennent (voir
[Joindre sur un prédicat spatial](../joins.md#first-improvement-the-boxes-in-the-condition)).

Sur des données réelles, la boîte écarte la plus grande partie du travail.  Autour de Sherbrooke, les municipalités qui
rencontrent un disque de 15 km :

![Carte des municipalités de l'Estrie autour de Sherbrooke et d'un disque de 15 km : 101 municipalités dont la boîte manque la boîte du disque sont rejetées par quatre comparaisons ; 18 boîtes la rencontrent ; parmi elles, 4 municipalités ne rencontrent pas le disque, et 14 le rencontrent](../images/maps/bbox-filter-estrie.svg)

<small>Données : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie, code et nom seulement ; généralisé par le serveur.</small>

À regarder : sur 119 municipalités, 101 sont réglées par quatre comparaisons chacune ; le test exact s'exécute sur 18,
et 4 d'entre elles sont de fausses candidates, des boîtes qui se rencontrent alors que les formes ne se rencontrent
pas.

## Des boîtes à un index {#from-boxes-to-an-index}

Dans une base de données comme PostGIS, les boîtes vont dans un *index spatial*, un arbre de boîtes gardé à côté de la
table, et le planificateur de requêtes le parcourt avant de lire une ligne.  SuperDB n'a ni une telle structure ni de
planificateur pour une condition spatiale.  L'extension garde les deux étapes et les exprime dans ce que SuperDB
exécute bien :
- **la boîte comme donnée** : une géométrie peut porter sa boîte, et les prédicats la lisent
  ([L'indexation spatiale à la manière de l'ADM](../spatial-indexing.md)) ;
- **l'index comme tables** : pour deux couches, une étape de préparation écrit les boîtes, avec des clés sur une
  grille, et les arêtes des polygones dans des tables ordinaires d'une base de données SuperDB, les *jeux de données
  préparés* ; la jointure spatiale devient alors des jointures sur des clés égales, que SuperDB exécute comme des
  jointures par hachage
  ([Joindre sur un prédicat spatial](../joins.md#the-superdb-way-an-index-made-of-tables-a-join-on-equal-keys)).

La relation reste logique : « l'adresse se trouve dans la municipalité ».  Sa mise en œuvre, ce sont des boîtes, des
clés et des tables, et le résultat est un ensemble de paires de clés, `{pid, fid}`, rejointes aux attributs comme dans
tout modèle de données.

| Combien | Écrire |
|---|---|
| quelques points, quelques polygones | un prédicat scalaire dans `where` ou dans `ON`, le test de boîte d'abord, sous forme de condition |
| une couche face à une boîte fixe | un filtre sur la boîte enregistrée, sur une couche triée par une clé spatiale |
| deux couches | préparer, puis situer ou mettre en relation : [geo_locate](../super-sql/operators/geo_locate.md) pour des points, [geo_relate](../super-sql/operators/geo_relate.md) ou [geo_de9im_staged](../super-sql/operators/geo_de9im.md) pour des polygones |

Voir aussi : [Filtrer par boîte, puis affiner](../super-sql/functions/st_bbox.md#filter-by-box-then-refine),
[st_expand](../super-sql/functions/st_bbox.md#st_expand) pour une boîte autour d'un point à une distance donnée.

Suivant : [Construire des géométries](building.md).
