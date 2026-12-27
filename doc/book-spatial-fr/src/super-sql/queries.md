# Requêtes {#queries}

Une requête spatiale est une [requête](https://superdb.org/super-sql/queries.html) SuperSQL
dont les déclarations viennent des fichiers de la bibliothèque.

## Inclure la bibliothèque {#including-the-library}

L'option `-I` de `super` lit un fichier de déclarations avant la requête
donnée avec `-c`. On peut la répéter ; un fichier a besoin des fichiers dont il
emploie les fonctions, dans n'importe quel ordre (voir le tableau dans
[Installation](../getting-started/install.md#the-library), et `lib/DEPENDS`) :

```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -c "<query>" <input>
```

Une requête à vous peut aussi aller dans un fichier, après ses déclarations, et être
incluse de la même façon :

```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I my-query.spq <input>
```

## Pipelines et SQL {#pipes-and-sql}

Les fonctions s'emploient dans n'importe quelle expression, en syntaxe de pipeline ou en SQL. Les
exemples ci-dessous s'exécutent dans le dossier des fichiers de la bibliothèque, sur les
trois zones de [Où êtes-vous?](../getting-started/where-are-you.md) :

```mdtest-input areas.json
{"name":"Old Town","geometry":{"type":"Polygon","coordinates":[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]}}
{"name":"Harbour","geometry":{"type":"Polygon","coordinates":[[[-71.200,46.808],[-71.190,46.808],[-71.190,46.818],[-71.200,46.818],[-71.200,46.808]]]}}
{"name":"Plains","geometry":{"type":"Polygon","coordinates":[[[-71.230,46.795],[-71.215,46.795],[-71.215,46.808],[-71.230,46.808],[-71.230,46.795]]]}}
```
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "SELECT name, round(st_area(geometry) / 1e4) AS hectares ORDER BY hectares DESC" ~/areas.json
```
```mdtest-output
{name:"Plains",hectares:165.}
{name:"Old Town",hectares:127.}
{name:"Harbour",hectares:85.}
```
Plains est la plus grande : 0,015° de largeur comme Old Town, et 0,013° de hauteur contre
0,010°. `round` garde un `float64`, que `-s` affiche avec un point final.

Les opérateurs sont des étapes du pipeline. Chacun reçoit des lignes d'une forme documentée et
émet des lignes d'une autre forme ; ils se combinent donc avec les opérateurs de SuperSQL :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "values {pid:name, geometry} | geo_area | sort -r a | head 2 | values {name:pid, hectares:round(a / 1e4)}" ~/areas.json
```
```mdtest-output
{name:"Plains",hectares:165.}
{name:"Old Town",hectares:127.}
```
`geo_area` ne renvoie que `{pid, a}`, les mêmes mètres carrés que `st_area` ;
c'est pourquoi le nom voyage sous `pid`. Une géométrie null ou vide ne donne aucune
ligne plutôt qu'une erreur : la sortie peut donc compter moins de lignes que l'entrée.

## Requêtes sur des fichiers, requêtes sur une base de données {#queries-on-files-queries-on-a-database}

Les fonctions scalaires, et les opérateurs qui traitent une ligne à la fois
([geo_area](operators/geo_area.md),
[geo_point_on_surface](operators/geo_point_on_surface.md)), s'exécutent avec
`super` sur des fichiers et sur l'entrée standard.

Les opérateurs qui mettent des couches en relation ([geo_locate](operators/geo_locate.md),
[geo_relate](operators/geo_relate.md),
[geo_de9im_staged](operators/geo_de9im.md),
[geo_intersection_area](operators/geo_intersection_area.md),
[geo_validate](operators/geo_validate.md)) lisent des tables préparées dans une
[base de données SuperDB](https://superdb.org/database/intro.html) et s'exécutent avec
`super db`. Ils suivent quatre étapes :

1. créer les tables, une fois, avec `super db create` ;
2. charger les couches ;
3. préparer chaque couche avec un opérateur [geo_prepare](operators/geo_prepare.md),
   qui charge ses arêtes, ses bandes et ses boîtes dans les tables ;
4. interroger : l'opérateur reçoit les noms des couches en arguments, par exemple
   `geo_locate 'regions'`.

Les étapes 1 à 3 construisent l'équivalent d'un index spatial (voir
[Les jeux de données préparés comme index spatial](../postgis.md#prepared-datasets-as-a-spatial-index)).
On ne les refait que si une couche change. La page de chaque opérateur montre les
quatre étapes sur un petit exemple.

Ces opérateurs lisent toujours les tables sur la branche `main` de la base de données (`from <table>@main`). Sous
`super -c`, qui n'a pas de base de données, la requête s'arrête avant de lire quoi que ce soit, et la première ligne de l'erreur est

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(l'endroit de la première lecture d'une table). Avant cette règle, `super -c` lisait plutôt un fichier portant le nom de la table dans le
dossier courant, et le relisait une fois par ligne d'entrée : les résultats étaient faux ([Changements](../changes.md)). L'introduction
de chaque famille énumère ses opérateurs qui lisent des tables.

## Erreurs {#errors}

Une fonction qui reçoit une valeur qu'elle ne sait pas traiter renvoie une
[valeur d'erreur](https://superdb.org/super-sql/types/error.html) qui porte
l'entrée, plutôt que `NULL` : une requête peut ainsi trouver les lignes fautives avec
`is_error` ou `has_error`, et les autres passent.
