# st_centroid {#st_centroid}

*Fonction*

le centre de masse d'une géométrie

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre).  Les exemples s'exécutent dans le
répertoire `lib/`.  Les géométries sont des valeurs GeoJSON ou typées ; l'une ou l'autre forme est acceptée en argument
(voir [Types](../types.md) et [Requêtes sur les géométries typées](../typed-geometries.md)) ; les noms s'écrivent
seulement en minuscules (`st_area`, pas `ST_Area`) : les fonctions utilisateur de SuperSQL sont sensibles à la casse.

Le centroïde est le point d'équilibre d'une forme.  Il n'est pas forcément sur la forme : le centroïde d'un croissant, d'un
anneau de terre autour d'un lac ou d'un polygone percé d'un grand trou peut tomber à l'extérieur (l'exemple ci-dessous).
Pour un point garanti à l'intérieur d'un polygone, afin de placer une étiquette ou de situer le polygone, employez
[geo_point_on_surface](../operators/geo_point_on_surface.md).

Le centroïde est calculé dans le plan de la longitude et de la latitude, comme PostGIS sur `geometry` (GEOS) : sur de vrais
polygones, il concorde avec GEOS à 1e-11 degré près.

| Fonction | Renvoie |
|---|---|
| [`st_centroid`](#st_centroid) | Point |

## st_centroid {#st_centroid-1}

```
st_centroid(g geometry) -> Point
```

PostGIS : `ST_Centroid(geom)`.

Le centroïde des parties de plus haute dimension : pondéré par la superficie pour les polygones (trous soustraits, quel que
soit le sens d'enroulement), par la longueur pour les lignes (les milieux des segments), la moyenne des positions pour les
points.  Un polygone de superficie nulle se rabat sur ses anneaux pris comme des lignes, une ligne de longueur nulle sur ses
positions ; une géométrie vide donne null.  Chaque anneau est sommé à partir de sa première position, ce qui préserve les
chiffres des petits polygones éloignés de l'origine.

Différence avec PostGIS : planaire, comme sur `geometry` ; PostGIS sur `geography` emploie un centroïde sphérique.  Pour une ligne de longueur nulle ou un polygone de superficie nulle, GEOS (et cette fonction) se rabat sur les éléments de dimension inférieure.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_centroid({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}), st_centroid({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})]"
```
```mdtest-output
[{type:"Point",coordinates:[-71.24999999999999,46.849999999999994]},{type:"Point",coordinates:[-71.25000000000001,46.825]}]
```

Le trou est centré dans le carré : le centroïde est donc le centre du carré, qui se trouve dans le trou.  Les deux segments
de la ligne ont la même longueur : son centroïde est donc la moyenne de leurs milieux, (-71,275 ; 46,825) et
(-71,225 ; 46,825), sous le sommet à 46,85 : aucun des deux centroïdes n'est sur sa géométrie.

## En SQL {#in-sql}

Les mêmes fonctions dans une requête SQL, sur ce fichier :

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

Sans son trou, le carré donne exactement -71,25, là où l'exemple ci-dessus donnait -71,24999999999999 : le dernier chiffre
dépend des sommes ; comparez donc les centroïdes avec une tolérance, pas par égalité.

## Voir aussi {#see-also}

- [geo_point_on_surface](../operators/geo_point_on_surface.md), un point à coup sûr à l'intérieur de chaque polygone
- PostGIS [ST_Centroid](https://postgis.net/docs/ST_Centroid.html)
