# Joindre sur un prédicat spatial {#joining-on-a-spatial-predicate}

La requête spatiale la plus courante joint deux couches selon une relation : la région qui contient chaque point, les
zones situées dans chaque région. Il s'agit d'une jointure ordinaire, dont la condition est un test sur les formes
plutôt qu'une égalité de clés (la page [Rectangles englobants, index et jointures spatiales](geospatial/boxes.md) en
présente le principe). Sous sa forme la plus directe, elle teste chaque paire ; l'enjeu consiste à ne tester que les
paires dont les rectangles englobants se rencontrent. Cette page présente trois façons d'écrire la requête, de la plus
simple à celle qui convient aux grands volumes : un prédicat dans la condition de jointure, puis les rectangles
englobants ajoutés à la condition, enfin l'approche propre à SuperDB, soit un index constitué de tables et une jointure
sur des clés égales. Dans le livre de SuperDB, voir l'opérateur
[join](https://superdb.org/super-sql/operators/join.html), le [JOIN](https://superdb.org/super-sql/sql/join.html) de
SQL, et [Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition).

> [!NOTE]
> **Pour les utilisateurs de PostGIS.** PostGIS écrit la requête comme une jointure ordinaire dont la condition
> est un appel de fonction, et laisse le planificateur de requêtes exploiter l'index :
>
> ```sql
> CREATE INDEX ON regions USING GIST (geom);
>
> SELECT p.pid, m.name
> FROM points AS p
> JOIN regions AS m ON ST_Contains(m.geom, p.geom);
> ```
>
> Le planificateur reconnaît dans `ST_Contains` un test `&&` implicite (les rectangles englobants se chevauchent-ils ?).
> Il transforme donc la jointure en une recherche, pour chaque point, dans l'index GiST (un R-tree des rectangles
> englobants des régions), suivie d'un test exact dans GEOS sur chaque candidat. La requête dit *quoi* ; l'index
> et le planificateur décident *comment*. SuperDB ne dispose pas d'un planificateur capable de traiter ce
> type de condition : l'extension exprime donc chaque étape explicitement dans la requête.

## Un prédicat dans la condition de jointure {#a-predicate-in-the-join-condition}

L'extension spatiale pour SuperDB fournit le prédicat sous forme de fonction scalaire,
[spatial.contains](super-sql/functions/st_predicates.md), et SuperDB l'accepte dans une condition de jointure. Les
exemples emploient deux carrés adjacents et quatre points : un dans West (ouest), un sur le côté commun, un hors
des deux carrés, un dans East (est).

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
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p JOIN regions AS m
    ON spatial.contains(m.geometry, spatial.point(p.lon, p.lat))
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

Le résultat est juste : le point 2, situé sur la frontière, n'est pas *contenu*, et PostGIS donne la même réponse.
Le traitement est cependant inefficace. Une jointure dont la condition n'est pas une égalité s'exécute en **boucle
imbriquée** : chaque point est comparé à chaque région, et chaque test lit toutes les arêtes du polygone. Le
planificateur de requêtes ne dispose d'aucun index.

### Première amélioration : les rectangles englobants dans la condition {#first-improvement-the-boxes-in-the-condition}

Le test des rectangles englobants peut être écrit explicitement dans la condition. Une fois le rectangle englobant de
chaque région calculé, quatre comparaisons suffisent à rejeter la plupart des paires, et le test exact ne devrait
plus s'exécuter que sur les candidats. Il existe deux façons de l'écrire.

**Avec `AND`.** C'est la forme que la plupart des utilisateurs de SQL écrivent spontanément :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p
  JOIN (SELECT name, geometry, spatial.xmin(geometry) AS x0, spatial.xmax(geometry) AS x1,
               spatial.ymin(geometry) AS y0, spatial.ymax(geometry) AS y1 FROM regions) AS m
    ON p.lon >= m.x0 AND p.lon <= m.x1 AND p.lat >= m.y0 AND p.lat <= m.y1
       AND spatial.intersects(m.geometry, spatial.point(p.lon, p.lat))
  ORDER BY pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

et en syntaxe de pipeline de traitement :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from pts
  | join (from regions | values {name, geometry,
                             x0:spatial.xmin(geometry), x1:spatial.xmax(geometry),
                             y0:spatial.ymin(geometry), y1:spatial.ymax(geometry)}) as {P, M}
    on P.lon >= M.x0 and P.lon <= M.x1 and P.lat >= M.y0 and P.lat <= M.y1
       and spatial.intersects(M.geometry, spatial.point(P.lon, P.lat))
  | values {pid:P.pid, name:M.name}
  | sort pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

(`spatial.intersects` conserve le point 2, situé sur la frontière des deux carrés.) Le résultat est juste, mais le
[`and`](https://superdb.org/super-sql/expressions/logic.html) de SuperDB **n'évalue pas** en court-circuit. SuperDB
évalue en effet une expression sur tout un vecteur de lignes à la fois, et le `and` vectoriel évalue ses deux côtés sur
chaque ligne. Le test exact s'exécute donc encore sur chaque paire, y compris celles que le test des rectangles
englobants rejette. (Nous avons proposé à l'équipe de SuperDB un `and` à évaluation en court-circuit ; il n'est pas
encore disponible : voir [Orientations futures](intro.md#future-directions).)

**Solution actuelle : une expression conditionnelle.** Une
[expression conditionnelle](https://superdb.org/super-sql/expressions/conditional.html) n'évalue chaque branche que sur
les lignes qui l'empruntent : le test exact ne s'exécute donc que là où les rectangles englobants se rencontrent. En
SQL, on l'écrit avec `CASE` :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM pts AS p
  JOIN (SELECT name, geometry, spatial.xmin(geometry) AS x0, spatial.xmax(geometry) AS x1,
               spatial.ymin(geometry) AS y0, spatial.ymax(geometry) AS y1 FROM regions) AS m
    ON CASE WHEN p.lon >= m.x0 AND p.lon <= m.x1 AND p.lat >= m.y0 AND p.lat <= m.y1
            THEN spatial.intersects(m.geometry, spatial.point(p.lon, p.lat)) ELSE false END
  ORDER BY pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

et en syntaxe de pipeline, avec `? :` :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from pts
  | join (from regions | values {name, geometry,
                             x0:spatial.xmin(geometry), x1:spatial.xmax(geometry),
                             y0:spatial.ymin(geometry), y1:spatial.ymax(geometry)}) as {P, M}
    on (P.lon >= M.x0 and P.lon <= M.x1 and P.lat >= M.y0 and P.lat <= M.y1)
       ? spatial.intersects(M.geometry, spatial.point(P.lon, P.lat)) : false
  | values {pid:P.pid, name:M.name}
  | sort pid, name"
```
```mdtest-output
{pid:1,name:"West"}
{pid:2,name:"East"}
{pid:2,name:"West"}
{pid:4,name:"East"}
```

Ces deux formes restent des boucles imbriquées : le test des rectangles englobants est peu
coûteux, mais il s'exécute sur chaque paire.
Le même principe vaut pour `where` : un filtre peu coûteux dans un premier `where`, suivi du filtre coûteux dans
un second `where`, ne soumet au second que les lignes retenues par le premier.

### L'approche SuperDB : un index constitué de tables, une jointure sur des clés égales {#the-superdb-way-an-index-made-of-tables-a-join-on-equal-keys}

SuperDB est particulièrement efficace pour les jointures sur des *clés égales*, qu'il exécute par hachage sur des
colonnes d'entiers.
L'extension transforme donc l'index spatial en tables, et le prédicat en jointures sur des clés :
1. **préparer** les polygones, une seule fois, avec [spatial.prepare_locate](super-sql/operators/geo_locate.md) : leurs
   rectangles englobants reçoivent des clés dans une grille à plusieurs niveaux (table `geo_boxes`), et leurs arêtes
   sont découpées en bandes horizontales (table `geo_bands`). Ces jeux de données préparés jouent le rôle d'un index
   spatial (le `CREATE INDEX … USING GIST` de PostGIS) ;
2. **situer** les points avec [spatial.locate](super-sql/operators/geo_locate.md) : chaque point est confronté aux
   rectangles englobants de ses cellules de grille (c'est la recherche dans l'index), puis les arêtes des polygones
   candidats dans sa bande (c'est le test exact, un comptage de croisements en entiers). L'opérateur produit
   `{pid, fid, loc}`, où `loc` vaut 1 à l'intérieur et 2 sur la frontière ;
3. **joindre** le résultat au reste de la table sur `fid`, par une jointure d'égalité ordinaire.

```mdtest-command dir=lib
super db -attach ~/lake -o /dev/null -c "import spatial from regions | values {layer:'regions', fid, geometry} | spatial.prepare_locate"
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM (FROM pts | spatial.locate 'regions') AS p
  JOIN regions AS m ON p.fid = m.fid
  WHERE p.loc = 1
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

`spatial.locate` renvoie le point 2 deux fois, une fois par carré, avec `loc` à 2 : `WHERE p.loc = 1` donne la
réponse de `spatial.contains`, et sans cette clause, la requête donne celle de `spatial.intersects`. Le point 3 n'est
contenu dans aucun rectangle englobant et n'obtient aucune ligne : un point situé hors de tout polygone est absent de la
sortie, au lieu d'y figurer avec un `fid` null.

L'étape spatiale produit des clés (`pid`, `fid`) ; tous les autres renseignements sur les points et les régions
sont rattachés par des jointures sur ces clés. La géométrie n'est donc jamais transportée avec les attributs.

### Quelle forme employer {#which-form-to-use}

Ces formes donnent le même résultat ; elles diffèrent par le volume de calcul. Le prédicat scalaire dans `ON`,
avec ou sans les rectangles englobants, forme une boucle imbriquée : son coût croît comme le produit points × polygones,
et chaque test exact lit toutes les arêtes de son polygone (`spatial.contains` est écrite en SuperSQL). Cette forme
convient à quelques centaines de points et à quelques polygones. Le test des rectangles englobants évite la plupart
des tests exacts, à condition d'être écrit comme une expression conditionnelle, mais il s'exécute encore sur chaque
paire.

La préparation suivie de la localisation demande un travail proportionnel au nombre de points, au nombre de polygones
candidats pour chaque point (ceux dont le rectangle englobant le contient) et au nombre d'arêtes de chaque candidat dans
la bande du point. Pour des couches ordinaires, dont les rectangles englobants se chevauchent peu et dont les frontières
ne sont pas extrêmement détaillées, ce travail croît presque linéairement avec la taille des entrées. Il augmente quand
de nombreux rectangles englobants se chevauchent (polygones imbriqués, ou longs et minces) ou quand les frontières
comptent un très grand nombre d'arêtes. Pour des couches entières, il convient donc de préparer, puis de situer.

## Entre deux couches de polygones {#polygons-against-polygons}

On recherche maintenant les zones situées dans une région : la jointure porte cette fois sur deux couches de
polygones.

> [!NOTE]
> **Pour les utilisateurs de PostGIS.** La même requête dans PostGIS :
>
> ```sql
> SELECT z.fid, m.name
> FROM zones AS z
> JOIN regions AS m ON ST_Within(z.geom, m.geom);
> ```

L'extension n'a pas de prédicat scalaire pour deux polygones (`spatial.within`, appliquée à deux polygones, renvoie
une erreur qui oriente vers les opérateurs), car le test d'une paire de polygones peut exiger le
parcours de toutes les arêtes des deux. Les étapes sont les mêmes que pour les points :
1. **préparer** les deux couches avec [spatial.prepare](super-sql/operators/geo_prepare.md) ;
2. **trouver les candidats**, c'est-à-dire les paires dont les rectangles englobants se rencontrent, par une jointure
   sur la table `geo_boxes` (ici une jointure sur les rectangles englobants ; pour les grandes couches, les clés de
   grille de `spatial.prepare` jouent ce rôle) ;
3. **appliquer le prédicat** : [spatial.relate](super-sql/operators/geo_relate.md) transforme les paires `{a, b}` en
   `{a, b, intersects, within}` à partir des contacts entre leurs arêtes
   ([spatial.contacts](super-sql/operators/geo_relate.md), calculés une seule fois pour les deux couches) ;
4. **joindre** les attributs sur les clés.

La couche `zones` contient un rectangle qui chevauche les deux carrés (1), un petit carré dans West (2) et un carré
éloigné (3).

```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a contacts" \
         "fid regions" "fid zones"; do
  super db -attach ~/lake2 create -q -orderby $t
done
super db -attach ~/lake2 load -q -use regions ~/regions.json
super db -attach ~/lake2 load -q -use zones ~/zones.json
for l in regions zones; do
  super db -attach ~/lake2 -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare"
done
super db -attach ~/lake2 -o /dev/null -c "import spatial spatial.contacts 'zones', 'regions' | load contacts"
super db -attach ~/lake2 -s -c "import spatial
  SELECT z.fid AS a, m.fid AS b
  FROM geo_boxes AS z JOIN geo_boxes AS m
    ON z.x0 <= m.x1 AND z.x1 >= m.x0 AND z.y0 <= m.y1 AND z.y1 >= m.y0
  WHERE z.layer = 'zones' AND m.layer = 'regions'
  | spatial.relate 'zones', 'regions'
  | where within
  | fork (pass) (from regions)
  | join as {R, M} on R.b = M.fid
  | values {zone:R.a, region:M.name}"
```
```mdtest-output
{zone:2,region:"West"}
```

La zone 1 intersecte les deux carrés, sans être contenue dans aucun ; la zone 3 n'a aucun candidat. Pour les autres
prédicats (`ST_Touches`, `ST_Overlaps`, la matrice complète de `ST_Relate`), remplacez l'étape 3 par
[spatial.de9im_staged](super-sql/operators/geo_de9im.md) ; pour la superficie des intersections
(`ST_Area(ST_Intersection(…))`), remplacez-la par [spatial.intersection_area](super-sql/operators/geo_intersection_area.md).

## Côte à côte {#side-by-side}

| | PostGIS | Extension |
|---|---|---|
| Index | `CREATE INDEX … USING GIST`, tenu à jour | opérateurs de préparation : tables ordinaires, à reconstruire après une modification |
| Candidats | recherche dans le R-tree, choisie par le planificateur | jointure sur des clés de grille ou sur des rectangles englobants, écrite dans la requête |
| Test exact | GEOS, virgule flottante | opérateurs sur des entiers (1e-7 degré), exact |
| Attributs | dans la même ligne que la géométrie | rattachés par jointure sur `fid` / `pid` |
| Prédicat dans `ON` | exploite l'index | boucle imbriquée : petites entrées seulement |