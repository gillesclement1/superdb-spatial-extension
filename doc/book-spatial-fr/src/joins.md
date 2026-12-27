# Joindre sur un prédicat spatial {#joining-on-a-spatial-predicate}

La requête spatiale la plus courante joint deux couches sur une relation : quelle région contient chaque point,
quelles zones se trouvent dans quelle région. C'est une jointure ordinaire dont la condition est un test sur les
formes plutôt qu'une égalité de clés (voir [Boîtes, index et jointures spatiales](geospatial/boxes.md) pour
l'idée). Écrite naïvement, elle teste chaque paire ; tout le travail consiste à ne tester que les paires dont les
boîtes se rencontrent. Cette page montre la requête de trois façons, de la plus simple à celle qui passe à
l'échelle : un prédicat dans la condition de jointure, les boîtes ajoutées à la condition, et la façon SuperDB, un
index fait de tables et une jointure sur des clés égales. Dans le livre de SuperDB, voir l'opérateur
[join](https://superdb.org/super-sql/operators/join.html), le
[JOIN](https://superdb.org/super-sql/sql/join.html) de SQL, et
[Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition).

> [!NOTE]
> **Pour les utilisateurs de PostGIS.** PostGIS écrit la requête comme une jointure ordinaire dont la condition
> est un appel de fonction, et laisse le planificateur se servir de l'index :
>
> ```sql
> CREATE INDEX ON regions USING GIST (geom);
>
> SELECT p.pid, m.name
> FROM points AS p
> JOIN regions AS m ON ST_Contains(m.geom, p.geom);
> ```
>
> Le planificateur voit `ST_Contains`, qui porte un test `&&` caché (les boîtes se chevauchent), et transforme la
> jointure en une recherche dans l'index GiST (un arbre R des boîtes englobantes des régions) pour chaque point,
> puis en test exact dans GEOS sur chaque candidat. La requête dit *quoi* ; l'index et le planificateur décident
> *comment*. SuperDB n'a pas de planificateur pour ce genre de condition : l'extension écrit donc les étapes en
> toutes lettres.

## Un prédicat dans la condition de jointure {#a-predicate-in-the-join-condition}

L'extension offre le prédicat sous forme de fonction scalaire,
[st_contains](super-sql/functions/st_predicates.md), et SuperDB l'accepte
dans une condition de jointure. Les exemples emploient deux carrés adjacents et quatre
points : dans West (ouest), sur le côté commun, hors des deux, dans East (est).

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input pts.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.2,"lat":46.85}
{"pid":3,"lon":-71.15,"lat":46.95}
{"pid":4,"lon":-71.12,"lat":46.81}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_bands" "fid geo_boxes" "fid regions" "pid pts"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use pts ~/pts.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p JOIN regions AS m
    ON st_contains(m.geometry, st_point(p.lon, p.lat))
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

Le résultat est juste (le point 2, sur la frontière, n'est pas *contenu* ; PostGIS
donne la même réponse), mais le travail ne l'est pas. Une jointure dont la
condition n'est pas une égalité s'exécute comme une **boucle imbriquée** : chaque point
est testé contre chaque région, et chaque test lit toutes les arêtes du
polygone. Le planificateur n'a aucun index à trouver.

### Première amélioration : les boîtes dans la condition {#first-improvement-the-boxes-in-the-condition}

On peut écrire le test des boîtes dans la condition. Avec les boîtes calculées
une fois par région, la plupart des paires sont rejetées par quatre comparaisons, et le
test exact n'a besoin de s'exécuter que sur les candidats. Il y a deux façons de
l'écrire.

**Avec `AND`.** La forme que la plupart des utilisateurs de SQL écrivent d'abord :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p
  JOIN (SELECT name, geometry, st_xmin(geometry) AS x0, st_xmax(geometry) AS x1,
               st_ymin(geometry) AS y0, st_ymax(geometry) AS y1 FROM regions) AS m
    ON p.lon >= m.x0 AND p.lon <= m.x1 AND p.lat >= m.y0 AND p.lat <= m.y1
       AND st_intersects(m.geometry, st_point(p.lon, p.lat))
  ORDER BY pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

et en syntaxe de pipeline :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from pts
  | join (from regions | values {name, geometry,
                             x0:st_xmin(geometry), x1:st_xmax(geometry),
                             y0:st_ymin(geometry), y1:st_ymax(geometry)}) as {P, M}
    on P.lon >= M.x0 and P.lon <= M.x1 and P.lat >= M.y0 and P.lat <= M.y1
       and st_intersects(M.geometry, st_point(P.lon, P.lat))
  | values {pid:P.pid, name:M.name}
  | sort pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

(`st_intersects` garde le point 2, sur la frontière des deux carrés.) Le
résultat est juste, mais le
[`and`](https://superdb.org/super-sql/expressions/logic.html) de SuperDB ne fait
**pas** d'évaluation en court-circuit : SuperDB évalue une expression sur tout un
vecteur de lignes à la fois, et le `and` vectoriel évalue ses deux côtés sur chaque
ligne. Le test exact s'exécute donc encore sur chaque paire, y compris celles que les
boîtes rejettent. (Un `and` en court-circuit a été proposé à l'équipe de SuperDB ; il
n'est pas offert : voir [Orientations futures](intro.md#future-directions).)

**Aujourd'hui : une expression conditionnelle.** Une
[expression conditionnelle](https://superdb.org/super-sql/expressions/conditional.html)
n'évalue chaque branche que sur les lignes qui la prennent : le test exact ne s'exécute
donc que là où les boîtes se rencontrent.
En SQL, avec `CASE` :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p
  JOIN (SELECT name, geometry, st_xmin(geometry) AS x0, st_xmax(geometry) AS x1,
               st_ymin(geometry) AS y0, st_ymax(geometry) AS y1 FROM regions) AS m
    ON CASE WHEN p.lon >= m.x0 AND p.lon <= m.x1 AND p.lat >= m.y0 AND p.lat <= m.y1
            THEN st_intersects(m.geometry, st_point(p.lon, p.lat)) ELSE false END
  ORDER BY pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

et en syntaxe de pipeline, avec `? :` :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from pts
  | join (from regions | values {name, geometry,
                             x0:st_xmin(geometry), x1:st_xmax(geometry),
                             y0:st_ymin(geometry), y1:st_ymax(geometry)}) as {P, M}
    on (P.lon >= M.x0 and P.lon <= M.x1 and P.lat >= M.y0 and P.lat <= M.y1)
       ? st_intersects(M.geometry, st_point(P.lon, P.lat)) : false
  | values {pid:P.pid, name:M.name}
  | sort pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

Les deux formes restent des boucles imbriquées : le test des boîtes coûte peu, mais il
se fait pour chaque paire. Il en va de même pour `where` : un filtre peu coûteux dans un
premier `where`, suivi du filtre coûteux dans un second `where`, ne teste que les lignes
qui passent le premier.

### La façon SuperDB : un index fait de tables, une jointure sur des clés égales {#the-superdb-way-an-index-made-of-tables-a-join-on-equal-keys}

Une jointure sur des *clés égales*, c'est ce que SuperDB exécute bien : une jointure
par hachage sur des colonnes entières. L'extension transforme donc l'index spatial en
tables, et le prédicat en jointures sur des clés :
1. **préparer** les polygones une fois,
   [geo_prepare_locate](super-sql/operators/geo_locate.md) : leurs boîtes reçoivent
   des clés dans une grille à plusieurs niveaux (table `geo_boxes`), et leurs arêtes
   sont coupées en bandes horizontales (table `geo_bands`). Ces jeux de données
   préparés jouent le rôle d'un index spatial (le `CREATE INDEX … USING GIST` de PostGIS) ;
2. **situer** les points, [geo_locate](super-sql/operators/geo_locate.md) :
   chaque point rencontre les boîtes de ses cellules de grille (la recherche dans
   l'index), puis les arêtes des polygones candidats dans sa bande (le test exact, un
   comptage de croisements en entiers). Il produit `{pid, fid, loc}`, `loc` valant 1 à
   l'intérieur et 2 sur la frontière ;
3. **joindre** le résultat au reste de la table sur `fid`, une jointure d'égalité
   ordinaire.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from regions | values {layer:'regions', fid, geometry} | geo_prepare_locate"
super db -attach ~/lake -I geo-rel.spq -s -c "
  SELECT p.pid AS pid, m.name AS name
  FROM (FROM pts | geo_locate 'regions') AS p
  JOIN regions AS m ON p.fid = m.fid
  WHERE p.loc = 1
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

`geo_locate` renvoie lui-même le point 2 deux fois, une fois par carré, avec `loc` 2 :
`WHERE p.loc = 1` donne la réponse de `st_contains`, et sans cette clause la
requête donne celle de `st_intersects`. Le point 3 ne se trouve dans aucune boîte et
n'obtient aucune ligne : un point dans aucun polygone est absent de la sortie, et non
renvoyé avec un `fid` null.

L'étape spatiale produit des clés (`pid`, `fid`), et tout le reste sur les
points et les régions revient par des jointures sur ces clés : la
géométrie ne voyage jamais avec les attributs.

### Quelle forme employer {#which-form-to-use}

Les formes diffèrent par la quantité de travail qu'elles font, pas par leur résultat.
Le prédicat scalaire dans `ON`, avec ou sans les boîtes, est une boucle imbriquée : son
travail croît comme points × polygones, et chaque test exact lit toutes les arêtes de
son polygone (`st_contains` est écrit en SuperSQL). Cela convient à quelques
centaines de points et à quelques polygones. Le test des boîtes épargne la plupart des
tests exacts, mais seulement s'il est écrit comme une expression conditionnelle, et il
se fait encore pour chaque paire.

Préparer puis situer fait un travail proportionnel aux points, aux polygones candidats
de chaque point (ceux dont la boîte le contient) et aux arêtes de chaque candidat dans
la bande du point. Pour des couches ordinaires, dont les boîtes se chevauchent peu et
dont les frontières ne sont pas extrêmement détaillées, c'est presque linéaire dans la
taille des entrées ; ce travail croît quand beaucoup de boîtes se chevauchent (polygones
imbriqués ou longs et minces) ou quand les frontières portent un très grand nombre
d'arêtes. Pour des couches, préparez puis situez.

## Polygones contre polygones {#polygons-against-polygons}

Les zones qui se trouvent dans une région : deux couches de polygones.

> [!NOTE]
> **Pour les utilisateurs de PostGIS.** La même requête dans PostGIS :
>
> ```sql
> SELECT z.fid, m.name
> FROM zones AS z
> JOIN regions AS m ON ST_Within(z.geom, m.geom);
> ```

L'extension n'a pas de prédicat scalaire pour deux polygones (`st_within` sur deux
polygones renvoie une erreur qui renvoie aux opérateurs) : une paire de polygones peut
coûter autant que toutes les arêtes des deux. Les étapes sont les mêmes que pour les
points :
1. **préparer** les deux couches, [geo_prepare](super-sql/operators/geo_prepare.md) ;
2. **candidats** : les paires dont les boîtes se rencontrent, une jointure sur la table
   `geo_boxes` (une jointure de boîtes ; les clés de grille de `geo_prepare` font de même
   pour les grandes couches) ;
3. **prédicat** : [geo_relate](super-sql/operators/geo_relate.md) transforme les
   paires `{a, b}` en `{a, b, intersects, within}`, à partir des contacts de
   leurs arêtes ([geo_contacts](super-sql/operators/geo_relate.md), calculés
   une fois pour les deux couches) ;
4. **joindre** aux attributs sur les clés.

Couche `zones` : un rectangle à cheval sur les deux carrés (1), un petit carré dans West
(2), un carré éloigné (3).

```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a geo_contacts" \
         "fid regions" "fid zones"; do
  super db -attach ~/lake2 create -q -orderby $t
done
super db -attach ~/lake2 load -q -use regions ~/regions.json
super db -attach ~/lake2 load -q -use zones ~/zones.json
for l in regions zones; do
  super db -attach ~/lake2 -I geo-rel.spq -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare"
done
super db -attach ~/lake2 -I geo-rel.spq -o /dev/null -c "geo_contacts 'zones', 'regions' | load geo_contacts"
super db -attach ~/lake2 -I geo-rel.spq -s -c "
  SELECT z.fid AS a, m.fid AS b
  FROM geo_boxes AS z JOIN geo_boxes AS m
    ON z.x0 <= m.x1 AND z.x1 >= m.x0 AND z.y0 <= m.y1 AND z.y1 >= m.y0
  WHERE z.layer = 'zones' AND m.layer = 'regions'
  | geo_relate 'zones', 'regions'
  | where within
  | fork (pass) (from regions)
  | join as {R, M} on R.b = M.fid
  | values {zone:R.a, region:M.name}"
```
```mdtest-output
{zone:2,region:"West"}
```

La zone 1 intersecte les deux carrés, mais n'est dans aucun des deux ; la zone 3 n'a
aucun candidat. Pour les autres prédicats (`ST_Touches`, `ST_Overlaps`, la matrice
complète de `ST_Relate`), remplacez l'étape 3 par
[geo_de9im_staged](super-sql/operators/geo_de9im.md) ; pour la superficie des
intersections (`ST_Area(ST_Intersection(…))`), par
[geo_intersection_area](super-sql/operators/geo_intersection_area.md).

## Côte à côte {#side-by-side}

| | PostGIS | Extension |
|---|---|---|
| Index | `CREATE INDEX … USING GIST`, tenu à jour | opérateurs de préparation : tables ordinaires, reconstruites après une modification |
| Candidats | recherche dans l'arbre R, choisie par le planificateur | jointure sur des clés de grille ou sur des boîtes, écrite dans la requête |
| Test exact | GEOS, virgule flottante | opérateurs sur des entiers (1e-7 degré), exact |
| Attributs | dans la même ligne que la géométrie | rejoints sur `fid` / `pid` |
| Prédicat dans `ON` | se sert de l'index | boucle imbriquée : petites entrées seulement |
