# Requêtes {#queries}

Une requête spatiale est une [requête](https://superdb.org/super-sql/queries.html) SuperSQL dont les déclarations
proviennent des fichiers de la bibliothèque.

## Inclure la bibliothèque {#including-the-library}

L'option `-I` de `super` lit un fichier de déclarations avant la requête passée avec `-c`. On peut la répéter. Chaque
fichier exige les fichiers dont il emploie les fonctions, dans n'importe quel ordre (voir le tableau de la page
[Installation](../getting-started/install.md#the-library) et le fichier `lib/DEPENDS`) :

```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -c "<query>" <input>
```

Vous pouvez aussi placer votre propre requête dans un fichier, après ses déclarations, et l'inclure de la même façon :

```
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I my-query.spq <input>
```

## Pipelines et SQL {#pipes-and-sql}

Les fonctions s'emploient dans n'importe quelle expression, en syntaxe de pipeline comme en SQL. Les exemples
ci-dessous s'exécutent dans le dossier des fichiers de la bibliothèque, sur les trois zones de la page
[Où êtes-vous ?](../getting-started/where-are-you.md) :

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
Plains est la plus grande zone : elle a la même largeur qu'Old Town, 0,015°, mais 0,013° de hauteur au lieu de
0,010°. `round` conserve un `float64`, que `-s` affiche suivi d'un point.

Les opérateurs forment des étapes du pipeline. Chacun reçoit des lignes d'une forme documentée et émet des lignes
d'une autre forme ; ils se combinent donc avec les opérateurs de SuperSQL :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "values {pid:name, geometry} | geo_area | sort -r a | head 2 | values {name:pid, hectares:round(a / 1e4)}" ~/areas.json
```
```mdtest-output
{name:"Plains",hectares:165.}
{name:"Old Town",hectares:127.}
```
`geo_area` ne renvoie que `{pid, a}`, en mètres carrés comme `st_area` : c'est pourquoi le nom circule dans le champ
`pid`. Une géométrie null ou vide ne produit aucune ligne, plutôt qu'une erreur ; la sortie peut donc compter moins de
lignes que l'entrée.

## Requêtes sur des fichiers, requêtes sur une base de données {#queries-on-files-queries-on-a-database}

Les fonctions scalaires, ainsi que les opérateurs qui traitent une ligne à la fois
([geo_area](operators/geo_area.md), [geo_point_on_surface](operators/geo_point_on_surface.md)), s'exécutent avec
`super`, sur des fichiers ou sur l'entrée standard.

Les opérateurs qui mettent des couches en relation ([geo_locate](operators/geo_locate.md),
[geo_relate](operators/geo_relate.md), [geo_de9im_staged](operators/geo_de9im.md),
[geo_intersection_area](operators/geo_intersection_area.md), [geo_validate](operators/geo_validate.md)) lisent des
tables préparées dans une [base de données SuperDB](https://superdb.org/database/intro.html) et s'exécutent avec
`super db`. Leur emploi suit quatre étapes :

1. créer les tables, une seule fois, avec `super db create` ;
2. charger les couches ;
3. préparer chaque couche avec un opérateur [geo_prepare](operators/geo_prepare.md), qui charge ses arêtes, ses
   bandes et ses boîtes dans les tables ;
4. interroger : l'opérateur reçoit les noms des couches en arguments, par exemple `geo_locate 'regions'`.

Les étapes 1 à 3 construisent l'équivalent d'un index spatial (voir
[Les jeux de données préparés comme index spatial](../postgis.md#prepared-datasets-as-a-spatial-index)). On ne les
refait que lorsqu'une couche change. La page de chaque opérateur illustre les quatre étapes sur un petit exemple.

Ces opérateurs lisent toujours les tables sur la branche `main` de la base de données (`from <table>@main`). Sous
`super -c`, qui ne dispose d'aucune base de données, la requête s'arrête donc avant toute lecture, et la première
ligne de l'erreur se lit ainsi :

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

L'erreur indique l'endroit de la première lecture d'une table. Avant cette règle, `super -c` lisait plutôt un fichier
portant le nom de la table dans le dossier courant, et le relisait pour chaque ligne d'entrée, ce qui faussait les
résultats ([Changements](../changes.md)). L'introduction de chaque famille énumère ceux de ses opérateurs qui lisent
des tables.

## Erreurs {#errors}

Une fonction qui reçoit une valeur qu'elle ne sait pas traiter renvoie une
[valeur d'erreur](https://superdb.org/super-sql/types/error.html) qui contient l'entrée, plutôt que `NULL`. Une requête
peut ainsi repérer les lignes fautives avec `is_error` ou `has_error`, tandis que les autres lignes passent.
