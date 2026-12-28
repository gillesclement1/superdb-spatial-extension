# Où êtes-vous ? {#where-are-you}

L'équivalent géométrique du programme « Hello World » porte sur un point et quelques zones : quelle zone
contient le point, et à quelle distance se trouvent les autres ? Les exemples s'exécutent dans le dossier des fichiers
de la bibliothèque (voir [Installation](install.md)).

## Un point, un polygone {#one-point-one-polygon}

La fonction `st_point(lon, lat)` construit un point ; le polygone, lui, s'écrit directement dans la requête
sous forme de valeur GeoJSON. Le point se trouve-t-il à l'intérieur ?
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_within(st_point(-71.207, 46.812), {type:'Polygon',coordinates:[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]})"
```
```mdtest-output
true
```
La réponse est une valeur SuperSQL ordinaire, ici un `bool`, et le polygone, un enregistrement ordinaire :
aucun type géométrique n'a besoin d'être construit au préalable.

## Une couche de zones {#a-layer-of-areas}

En pratique, les zones proviennent d'un fichier. Le fichier `areas.json` contient trois zones voisines, à
raison d'un enregistrement par ligne. Chaque ligne du fichier correspond à une ligne d'une couche : un nom et une
géométrie, côte à côte. (Un fichier GeoJSON enveloppe cette même ligne dans une Feature et place le nom dans
`properties` ; `values {...properties, geometry}` passe d'une forme à l'autre. Voir
[Formats de fichiers](../super-sql/preparer/formats.md).)
```mdtest-input areas.json
{"name":"Old Town","geometry":{"type":"Polygon","coordinates":[[[-71.215,46.808],[-71.200,46.808],[-71.200,46.818],[-71.215,46.818],[-71.215,46.808]]]}}
{"name":"Harbour","geometry":{"type":"Polygon","coordinates":[[[-71.200,46.808],[-71.190,46.808],[-71.190,46.818],[-71.200,46.818],[-71.200,46.808]]]}}
{"name":"Plains","geometry":{"type":"Polygon","coordinates":[[[-71.230,46.795],[-71.215,46.795],[-71.215,46.808],[-71.230,46.808],[-71.230,46.795]]]}}
```
Le point est nommé une seule fois au moyen d'une [constante](https://superdb.org/super-sql/declarations/constants.html),
puis la requête détermine sa position par rapport à chaque zone :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.207, 46.812) values {name, where: st_contains(geometry, here) ? 'inside' : st_intersects(geometry, here) ? 'on the boundary' : 'outside'} )" ~/areas.json
```
```mdtest-output
{name:"Old Town",where:"inside"}
{name:"Harbour",where:"outside"}
{name:"Plains",where:"outside"}
```
Le point se trouve à l'ouest de Harbour, qui commence au méridien -71,2, et au nord de Plains, qui s'arrête à
la latitude 46,808. L'ordre des tests a son importance : `st_intersects` est vrai à l'intérieur comme sur la
frontière. On évalue donc `st_contains` en premier.

## Sur la frontière {#on-the-boundary}

Old Town et Harbour ont en commun le méridien -71,2. Un point situé exactement sur ce méridien n'appartient à
l'intérieur d'aucune des deux zones, mais il touche les deux :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.2, 46.812) where st_intersects(geometry, here) | values {name, inside: st_contains(geometry, here)} )" ~/areas.json
```
```mdtest-output
{name:"Old Town",inside:false}
{name:"Harbour",inside:false}
```
Les tests détectent de façon certaine un point situé exactement sur une frontière, car ils arrondissent les positions
à une grille de 1e-7 degré (environ 1 cm) et calculent avec des entiers. La page
[Précision](../super-sql/types.md#precision) explique le sens de cette grille et ce qui la distingue de
l'exactitude des données.

## À quelle distance ? {#how-far}

Les distances sont géodésiques : elles s'expriment en mètres, sur l'ellipsoïde WGS 84. Elles valent 0 pour une
zone qui contient le point :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const here = st_point(-71.207, 46.812) values {name, m: round(st_distance(here, geometry))::int64} | sort m )" ~/areas.json
```
```mdtest-output
{name:"Old Town",m:0}
{name:"Harbour",m:534}
{name:"Plains",m:755}
```
Une distance se mesure jusqu'au point le plus proche de la frontière, et non jusqu'au centre. Les 534 m
séparent le point du côté de Harbour situé à l'est, sur le méridien -71,2 ; les 755 m le séparent du coin de
Plains, en (-71,215 ; 46,808). `st_distance` met en relation un point avec un point, une ligne ou un
polygone ; avec deux polygones, elle renvoie une erreur.

## Les paires de géométries acceptées par les prédicats {#which-pairs-the-predicates-take}

Les tests ci-dessus, `st_contains`, `st_within`, `st_intersects` et leurs semblables, s'appellent des
*prédicats spatiaux* : des fonctions qui renvoient vrai ou faux selon la relation entre deux formes.
Ils portent les noms de PostGIS, sans en reprendre tous les comportements : ils acceptent un point et un
point, ou un point et un polygone. Avec deux polygones, ou avec une ligne, ils renvoient une erreur plutôt
qu'une réponse :
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_intersects(st_makeenvelope(-71.3, 46.8, -71.2, 46.9), st_makeenvelope(-71.25, 46.85, -71.1, 47.0))"
```
```mdtest-output
error({message:"st: only point x point and point x polygon here; for polygon x polygon use geo_de9im_staged"})
```

Pour mettre en relation deux couches de polygones (les bâtiments situés en zone inondable, les municipalités
qui se touchent), employez les opérateurs conçus pour les couches entières :
[geo_relate](../super-sql/operators/geo_relate.md) (se rencontrent-ils ? l'un est-il dans l'autre ?) et
[geo_de9im_staged](../super-sql/operators/geo_de9im.md) (toutes les relations, tirées de la matrice DE-9IM).

## De nombreux points, de nombreuses zones {#many-points-many-areas}

Les fonctions scalaires comparent un point à une géométrie. Pour confronter toute une couche de points à
toute une couche de polygones, l'opérateur [geo_locate](../super-sql/operators/geo_locate.md) prépare d'abord
les polygones, une seule fois, dans une base de données SuperDB. Il situe ensuite chaque point par des
jointures sur des clés de grille. Les jeux de données préparés tiennent ainsi lieu d'index spatial, c'est-à-dire
d'une structure qui permet de trouver les quelques polygones voisins d'un point sans les tester tous.