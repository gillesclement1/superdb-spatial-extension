# Où êtes-vous? {#where-are-you}

Le « Hello World » de la géométrie, c'est un point et quelques zones : quelle zone contient le
point, et à quelle distance sont les autres?  Les exemples s'exécutent dans le dossier
des fichiers de la bibliothèque (voir [Installation](install.md)).

## Un point, un polygone {#one-point-one-polygon}

On construit un point avec `st_point(lon, lat)`, et un polygone est une valeur GeoJSON
écrite dans la requête.  Le point est-il à l'intérieur?
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_within(st_point(-71.207, 46.812), {type:'Polygon',coordinates:[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]})"
```
```mdtest-output
true
```
La réponse est une simple valeur SuperSQL, ici un `bool`, et le polygone, un simple
enregistrement : il n'y a aucun type géométrique à construire d'abord.

## Une couche de zones {#a-layer-of-areas}

Les vraies zones viennent d'un fichier.  En voici trois voisines, un enregistrement
par ligne, dans `areas.json`.  Chaque ligne est une ligne d'une couche : un nom et une
géométrie côte à côte.  (Un fichier GeoJSON enveloppe la même ligne dans une Feature,
avec le nom sous `properties` ; `values {...properties, geometry}` passe de
l'une à l'autre, voir [Formats de fichiers](../super-sql/preparer/formats.md).)
```mdtest-input areas.json
{"name":"Old Town","geometry":{"type":"Polygon","coordinates":[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]}}
{"name":"Harbour","geometry":{"type":"Polygon","coordinates":[[[-71.200,46.808],[-71.190,46.808],[-71.190,46.818],[-71.200,46.818],[-71.200,46.808]]]}}
{"name":"Plains","geometry":{"type":"Polygon","coordinates":[[[-71.230,46.795],[-71.215,46.795],[-71.215,46.808],[-71.230,46.808],[-71.230,46.795]]]}}
```
Nommez le point une fois avec une
[constante](https://superdb.org/super-sql/declarations/constants.html), et
demandez à chaque zone où il se trouve :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.207, 46.812) values {name, where: st_contains(geometry, here) ? 'inside' : st_intersects(geometry, here) ? 'on the boundary' : 'outside'} )" ~/areas.json
```
```mdtest-output
{name:"Old Town",where:"inside"}
{name:"Harbour",where:"outside"}
{name:"Plains",where:"outside"}
```
Le point se trouve à l'ouest de Harbour, qui commence au méridien -71,2, et
au nord de Plains, qui se termine à la latitude 46,808.  L'ordre des tests
compte : `st_intersects` est vrai à l'intérieur comme sur la frontière, donc
on pose d'abord la question à `st_contains`.

## Sur la frontière {#on-the-boundary}

Old Town et Harbour partagent le méridien -71,2.  Un point situé exactement sur ce méridien n'est dans
aucun des deux intérieurs, mais il touche les deux :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.2, 46.812) where st_intersects(geometry, here) | values {name, inside: st_contains(geometry, here)} )" ~/areas.json
```
```mdtest-output
{name:"Old Town",inside:false}
{name:"Harbour",inside:false}
```
Un point situé exactement sur une frontière y est trouvé à tout coup : les tests arrondissent les
positions à une grille de 1e-7 degré (environ 1 cm) et calculent avec des entiers.
Ce que signifie cette grille, et en quoi elle diffère de l'exactitude des données, est expliqué
dans [Précision](../super-sql/types.md#precision).

## À quelle distance? {#how-far}

Les distances sont géodésiques, en mètres sur l'ellipsoïde WGS 84, et valent 0 pour une
zone qui contient le point :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.207, 46.812) values {name, m: round(st_distance(here, geometry))::int64} | sort m )" ~/areas.json
```
```mdtest-output
{name:"Old Town",m:0}
{name:"Harbour",m:534}
{name:"Plains",m:755}
```
Une distance va jusqu'au point le plus proche de la frontière, pas jusqu'au centre :
534 m, c'est l'écart vers l'est jusqu'au côté de Harbour sur le méridien -71,2 ; 755 m, l'écart
jusqu'au coin de Plains en (-71,215 ; 46,808).  `st_distance` met en relation un point
avec un point, une ligne ou un polygone ; deux polygones donnent une erreur.

## Les paires que prennent les prédicats {#which-pairs-the-predicates-take}

Les tests ci-dessus, `st_contains`, `st_within`, `st_intersects` et leurs semblables,
s'appellent des *prédicats* : des fonctions qui répondent vrai ou faux sur la façon dont deux
formes sont en relation.  Ils portent les noms de PostGIS, mais pas tous ses
comportements : ils prennent un point et un point, ou un point et un polygone.  Deux
polygones, ou une ligne, donnent une erreur plutôt qu'une réponse :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_intersects(st_makeenvelope(-71.3, 46.8, -71.2, 46.9), st_makeenvelope(-71.25, 46.85, -71.1, 47.0))"
```
```mdtest-output
error({message:"st: only point x point and point x polygon here; for polygon x polygon use geo_de9im_staged"})
```

Pour mettre en relation deux couches de polygones (quels bâtiments sont situés dans une zone inondable,
quelles municipalités se touchent), employez les opérateurs conçus pour des couches entières :
[geo_relate](../super-sql/operators/geo_relate.md) (se rencontrent-ils, l'un est-il
dans l'autre) et [geo_de9im_staged](../super-sql/operators/geo_de9im.md)
(toutes les relations, à partir de la matrice DE-9IM).

## Beaucoup de points, beaucoup de zones {#many-points-many-areas}

Les fonctions scalaires testent un point contre une géométrie.  Pour une couche entière
de points contre une couche entière de polygones, l'opérateur
[geo_locate](../super-sql/operators/geo_locate.md) prépare les
polygones une fois dans une base de données SuperDB, puis situe chaque point par des jointures
sur des clés de grille : les jeux de données préparés jouent le rôle d'un index spatial, une
structure qui trouve les quelques polygones proches d'un point sans tous les tester.
