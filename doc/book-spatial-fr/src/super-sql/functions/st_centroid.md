# st_centroid {#st_centroid}

*Fonction*

Le centre de masse d'une géométrie

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le dossier `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent en minuscules seulement
(`st_area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont sensibles à la casse en SuperSQL.

Le centroïde est le point d'équilibre d'une géométrie. Il ne se trouve pas nécessairement sur la géométrie : le
centroïde d'un croissant, d'une bande de terre autour d'un lac ou d'un polygone percé d'un grand trou peut se
trouver à l'extérieur (voir l'exemple ci-dessous). Pour obtenir un point situé avec certitude à l'intérieur d'un
polygone, afin d'y placer une
étiquette ou de le situer, employez [geo_point_on_surface](../operators/geo_point_on_surface.md).

La fonction calcule le centroïde dans le plan de la longitude et de la latitude, comme PostGIS sur le type
`geometry` (GEOS). Sur des polygones réels, elle concorde avec GEOS à 1e-11 degré près.

| Fonction | Renvoie |
|---|---|
| [`st_centroid`](#st_centroid) | Point |

## st_centroid {#st_centroid-1}

```
st_centroid(g geometry) -> Point
```

PostGIS : `ST_Centroid(geom)`.

Le centroïde des parties de plus haute dimension. Pour les polygones, il est pondéré par la superficie (trous
soustraits, quel que soit le sens de parcours) ; pour les lignes, par la longueur (à partir des milieux des segments) ;
pour les points, c'est la moyenne des positions. Pour un polygone de superficie nulle, le calcul porte sur ses anneaux,
traités comme des lignes, et pour une ligne de longueur nulle, sur ses positions ; une géométrie vide donne null. La
somme de chaque anneau est calculée par rapport à sa première position, ce qui préserve la précision des petits
polygones éloignés de l'origine.

Différence avec PostGIS : le calcul est planaire, comme sur le type `geometry` ; sur `geography`, PostGIS emploie un
centroïde sphérique. Pour une ligne de longueur nulle ou un polygone de superficie nulle, GEOS (comme cette fonction)
se replie sur les éléments de dimension inférieure.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_centroid({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}), st_centroid({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})]"
```
```mdtest-output
[{type:"Point",coordinates:[-71.24999999999999,46.849999999999994]},{type:"Point",coordinates:[-71.25000000000001,46.825]}]
```

Le trou est centré dans le carré : le centroïde coïncide donc avec le centre du carré, qui se trouve dans le trou. Les
deux segments de la ligne ont la même longueur ; son centroïde est donc la moyenne de leurs milieux,
(-71,275 ; 46,825) et (-71,225 ; 46,825), et se trouve sous le sommet situé à 46,85. Aucun des deux centroïdes ne se
trouve sur sa géométrie.

## En SQL {#in-sql}

La même fonction, employée dans une requête SQL sur ce fichier :

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_centroid(g).coordinates AS c FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,c:[-71.25,46.849999999999994]}
{id:2,c:[-71.25000000000001,46.825]}
{id:3,c:[-71.25,46.85]}
```

Sans son trou, le carré donne exactement -71,25, là où l'exemple précédent donnait -71,24999999999999 : le dernier
chiffre dépend des sommes effectuées. Comparez donc les centroïdes avec une tolérance, et non par égalité.

## Voir aussi {#see-also}

- [geo_point_on_surface](../operators/geo_point_on_surface.md), un point situé avec certitude à l'intérieur de chaque polygone
- [ST_Centroid](https://postgis.net/docs/ST_Centroid.html) dans la documentation de PostGIS
