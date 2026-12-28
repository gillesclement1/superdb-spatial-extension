# geo_buffer {#geo_buffer}

*Opération en plusieurs étapes (un script de pilotage)*

Zones tampons : l'ensemble des points situés à moins d'une distance donnée d'une géométrie, ou la partie d'un polygone située à plus de cette distance de sa frontière

## Synopsis {#synopsis}

```
sh scripts/geo-buffer.sh D [Q] INPUT OUTPUT
```
```
entrée:  {fid: int64, geometry: Point | LineString | Polygon | MultiPoint | MultiLineString | MultiPolygon}  (degrés)
sortie:  {fid, geometry: MultiPolygon}   (degrés, sur la grille de 1e-7 degré ; aucune ligne quand la zone tampon est vide ;
                                         une géométrie null ou absente, non valide, ou une GeometryCollection :
                                         {fid, geometry: l'erreur {message, on}}, jamais une ligne perdue)
D        distance en mètres au sol ; D < 0 rétrécit les polygones (les points et les lignes ne donnent alors rien)
Q        segments par quart de cercle (8 par défaut, comme dans PostGIS)
```

Bibliothèque : `geo-buffer.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` et `st-extra.spq`), et le
script de pilotage `scripts/geo-buffer.sh`, qui construit les courbes décalées en une seule requête puis les transmet
à [geo_overlay](geo_overlay.md). L'équivalent PostGIS est `ST_Buffer(geom, D, 'quad_segs=Q')`, avec des extrémités et
des raccords arrondis.

## Description {#description}

**Construction.** L'opération parcourt une seule fois chaque anneau, décalé de D : les anneaux extérieurs et les
trous d'un polygone, avec l'intérieur à gauche ; une ligne, à l'aller puis au retour ; un point, isolément. Chaque
arête est translatée selon le sommet du disque (un polygone régulier de 4 Q côtés) qui s'appuie sur son côté. Là où
la frontière tourne en s'éloignant du côté décalé, les sommets du disque compris entre les deux arêtes forment un
raccord arrondi. Là où elle tourne vers ce côté, la courbe repasse par le sommet lui-même, comme dans GEOS et Clipper.
Chaque extrémité d'une ligne reçoit un demi-disque. La zone tampon est l'ensemble des points dont le **nombre
d'enroulement** autour de ces courbes est positif. C'est exactement la règle appliquée par la
[superposition spatiale](geo_overlay.md) : celle-ci découpe les courbes à leurs intersections et conserve, pour
chaque entité géographique, les faces dont le nombre d'enroulement est positif.

Ce passage par le sommet garantit l'exactitude de la règle. Si l'on parcourait plutôt des arcs en sens inverse (la
convolution de Guibas, Ramshaw et Stolfi), un petit trou que la zone tampon devrait combler, ou une petite partie de
polygone qu'une zone tampon négative devrait retirer, serait décalé à travers lui-même dans les deux sens. Il
conserverait alors un nombre d'enroulement de signe erroné.

**Référence.** Par définition, la zone tampon est l'union des *capsules* des segments (chaque segment élargi de D,
avec un demi-disque à chaque extrémité) et du polygone lui-même ; pour D < 0, c'est le polygone privé des capsules de
ses arêtes. `GEO_BUFFER=capsules` construit exactement cet ensemble. Ce calcul est lent, car les capsules voisines se
chevauchent et chaque paire de leurs arêtes doit être découpée, mais il est exact par construction. Le répertoire
`validation/buffer/` compare les deux méthodes sur des formes aléatoires (trous qui se comblent, parties étroites qui
disparaissent, contours ondulés denses) : leurs superficies concordent à 1e-5 près.

**Distances au sol.** L'opération construit les courbes dans la projection conique conforme de Lambert du Québec
(EPSG:32198). Comme cette projection est conforme, un disque y demeure un disque. D est multiplié par le facteur
d'échelle de la projection à la latitude de chaque sommet (`geo_lambert_scale` : 1,0022 à 45°, 0,9981 à 47°, 0,9925
à 53°). *Évolution envisagée :* d'autres projections seront ajoutées progressivement à `st_transform` (voir
[Projections prises en charge](../functions/st_transform.md#supported-projections)).

**Comparaison avec GEOS.** Sur les 11 524 terrains contaminés du Québec (points, lignes, polygones), l'écart moyen de
superficie atteint 0,02 % pour D = 100 m, et chaque zone tampon forme un polygone valide. Les écarts les plus
importants concernent deux cas. Le premier est une ligne presque fermée : la zone tampon y correspond à l'union des
capsules, alors que celle de GEOS en omet une partie. Le second regroupe des polygones qu'une zone tampon négative
efface presque entièrement : il en subsiste quelques mètres carrés, dans les deux implémentations. Le disque d'un
point concorde à 4e-5 près (la précision de la grille de 1e-7 degré).

## Exemples {#examples}

---

Soit un point, une ligne qui forme un coude et un rectangle percé d'un petit trou :

```mdtest-input lieux.json
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2056,46.8118]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.215,46.805],[-71.205,46.805],[-71.205,46.812]]}}
{"fid":3,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.80],[-71.23,46.80],[-71.23,46.81],[-71.25,46.81],[-71.25,46.80]],[[-71.2405,46.8048],[-71.2395,46.8048],[-71.2395,46.8052],[-71.2405,46.8052],[-71.2405,46.8048]]]}}
```

À 100 m, le résultat comprend un disque, une bande aux extrémités arrondies et le rectangle agrandi de 100 m, dont le
trou est comblé :

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 100 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "values {fid, polygons:len(geometry.coordinates), rings:len(geometry.coordinates[0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
```
```mdtest-output
{fid:1,polygons:1,rings:1,km2:0.031}
{fid:2,polygons:1,rings:1,km2:0.337}
{fid:3,polygons:1,rings:1,km2:2.256}
```

Le disque est un polygone de 32 côtés (0,0312 km², contre π × 0,01 = 0,0314 pour le cercle exact). Le trou, qui
mesure environ 76 m sur 44 m au sol, disparaît, car chacun de ses points se trouve à moins de 22 m de son bord.

---

À 20 m, le trou subsiste, mais rétréci :

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 20 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "where fid == 3 | values {fid, rings:len(geometry.coordinates[0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
```
```mdtest-output
{fid:3,rings:2,km2:1.804}
```

Comme 20 m représentent moins de la moitié des 44 m de hauteur du trou, il en subsiste environ 36 m sur 4,5 m (chaque
dimension, diminuée de 2 × 20 m). Le trou se comble à partir de 22 m.

---

Avec une distance négative, on conserve la partie située à plus de 300 m de la frontière : le trou, élargi de 300 m,
divise le rectangle en deux. À 600 m, il ne reste rien :

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh -300 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "values {fid, polygons:len(geometry.coordinates), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
sh ../scripts/geo-buffer.sh -600 ~/lieux.json ~/b.bsup 2> /dev/null
super -s -c "count()" ~/b.bsup
```
```mdtest-output
{fid:3,polygons:2,km2:0.161}
0
```

Au sol, le rectangle mesure environ 1,52 km sur 1,11 km. Après un retrait de 300 m à partir de ses bords, il reste
256 m au-dessus et au-dessous du centre, alors que le trou, agrandi de 300 m, s'étend sur 322 m. Il subsiste donc une
partie de chaque côté du trou. À −600 m, soit plus de la moitié de la hauteur (556 m), il ne reste rien.

---

Avec 4 segments par quart de cercle, l'approximation du disque est plus grossière. Elle compte 16 côtés, auxquels
s'ajoutent le sommet de fermeture et 2 sommets à l'intersection avec la zone tampon de la ligne, située à 50 m.
Chaque entité géographique conserve sa propre zone tampon, mais la superposition spatiale découpe les courbes de
toutes les entités à leurs intersections :

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 100 4 ~/lieux.json ~/b.bsup 2> /dev/null
super -s -c "where fid == 1 | values len(geometry.coordinates[0][0])" ~/b.bsup
```
```mdtest-output
19
```

## Usages courants {#common-uses}

![Carte de la rivière Saint-Charles à Québec, avec des bandes emboîtées de 10, 50, 100, 250 et 500 m le long de la rivière, et un médaillon de 1,5 km de large où se voient les bandes étroites](../../images/maps/riparian-bands-saint-charles.svg)

<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Cet exemple trace des bandes riveraines le long des 34 km de la rivière Saint-Charles, du lac Saint-Charles à
l'estuaire. La bande de 100 m couvre 6,4 km², soit moins que 2 × 100 m × 33,9 km = 6,8 km². En effet, dans les
méandres, les bandes des deux rives se chevauchent, de même que les bandes de tronçons voisins de la rivière. À
500 m, les méandres se comblent (28,1 km² au lieu de 33,9). Les segments de la rivière sont d'abord réunis en un seul
MultiLineString, afin que chaque zone tampon forme un seul polygone :

```mdtest-command dir=lib
super -o ~/river.bsup -c "aggregate c:=collect(geometry.coordinates)
  | values {fid:1, geometry:{type:'MultiLineString', coordinates:c}}" ../../../../data/grhq/saint-charles.jsonl
sh ../scripts/geo-buffer.sh 100 ~/river.bsup ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {km:round(st_length(geometry) / 100) / 10}" ~/river.bsup
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {polygons:len(geometry.coordinates), km2:round(st_area(geometry) / 1e4) / 100}" ~/b.bsup
```
```mdtest-output
{km:33.9}
{polygons:1,km2:6.4}
```

Le script [`scripts/maps/buffer-river.sh`](../../scripts/maps/buffer-river.sh) produit la carte (`sh
doc/book-spatial/src/scripts/maps/buffer-river.sh data map.svg`, exécuté à la racine du dépôt : cinq zones tampons,
environ 14 s). Chaque bande correspond à une zone tampon privée de la précédente ; leurs superficies sont de 0,68 ;
2,66 ; 3,06 ; 8,46 et 13,25 km².
