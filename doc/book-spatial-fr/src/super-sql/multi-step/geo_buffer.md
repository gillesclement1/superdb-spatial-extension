# geo_buffer {#geo_buffer}

*Opération en plusieurs étapes (un script pilote)*

Zones tampons : les lieux situés à une distance donnée d'une géométrie, ou la partie d'un polygone située plus loin que cette distance de sa frontière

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

Bibliothèque : `geo-buffer.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` et `st-extra.spq`), et le script pilote
`scripts/geo-buffer.sh`, qui construit les courbes décalées en une requête et les confie à
[geo_overlay](geo_overlay.md).  Équivalent dans PostGIS : `ST_Buffer(geom, D, 'quad_segs=Q')` avec des extrémités et des
raccords arrondis.

## Description {#description}

**La construction.**  Chaque anneau est suivi une fois, décalé de D (ses anneaux extérieurs et ses trous, intérieur à gauche ;
une ligne à l'aller et au retour ; un point seul).  Chaque arête se déplace selon le sommet du disque (un polygone régulier de
4 Q côtés) qui soutient son côté.  Là où la frontière tourne en s'éloignant du côté décalé, les sommets du disque entre les
deux arêtes forment un raccord arrondi ; là où elle tourne vers lui, la courbe revient par le sommet lui-même, comme le font
GEOS et Clipper ; les extrémités d'une ligne reçoivent un demi-disque.  La zone tampon est l'ensemble des points dont le
**nombre d'enroulement** autour de ces courbes est positif : exactement la règle de la [superposition](geo_overlay.md), qui
coupe les courbes là où elles se croisent et garde, pour chaque entité, les faces de nombre d'enroulement positif.

Revenir par le sommet, c'est ce qui garde la règle juste.  Avec des arcs parcourus à rebours (la convolution de Guibas,
Ramshaw et Stolfi), un petit trou que la zone tampon devrait combler, ou une petite partie d'un polygone qu'une zone tampon
négative devrait retirer, est décalé à travers lui-même dans les deux sens et garde un nombre d'enroulement du mauvais signe.

**La référence.**  La zone tampon est, par définition, l'union des *capsules* des segments (chaque segment élargi de D, avec
un demi-disque à chaque extrémité) et du polygone lui-même ; pour D < 0, le polygone moins les capsules de ses arêtes.
`GEO_BUFFER=capsules` construit exactement cela.  C'est lent, parce que les capsules voisines se chevauchent et que chaque
paire de leurs arêtes doit être coupée, mais c'est juste par construction.  `validation/buffer/` compare les deux sur des
formes aléatoires (trous qui se comblent, parties étroites qui disparaissent, contours ondulés denses) : ils concordent à
1e-5 de la superficie près.

**Des distances au sol.**  Les courbes sont construites dans la conique conforme de Lambert du Québec (EPSG:32198 ; d'autres
projections s'ajouteront peu à peu à `st_transform`, voir [Projections prises en charge](../functions/st_transform.md#supported-projections)).
Elle est conforme : un disque reste un disque ; D est multiplié par le facteur d'échelle de la projection à la latitude de
chaque sommet (`geo_lambert_scale` : 1,0022 à 45°, 0,9981 à 47°, 0,9925 à 53°).

**Comparée à GEOS** sur les 11 524 terrains contaminés du Québec (points, lignes, polygones) : l'écart moyen est de 0,02 % de
la superficie pour D = 100 m, et chaque zone tampon est un polygone valide.  Les plus grands écarts sont une ligne presque
fermée, où la zone tampon est égale à l'union des capsules et où celle de GEOS perd une partie, et des polygones qu'une zone
tampon négative retire presque, où il reste quelques mètres carrés d'un côté comme de l'autre.  Le disque d'un point
concorde à 4e-5 près (la grille de 1e-7 degré).

## Exemples {#examples}

---

Un point, une ligne avec un coin, et un rectangle avec un petit trou :

```mdtest-input lieux.json
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2056,46.8118]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.215,46.805],[-71.205,46.805],[-71.205,46.812]]}}
{"fid":3,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.80],[-71.23,46.80],[-71.23,46.81],[-71.25,46.81],[-71.25,46.80]],[[-71.2405,46.8048],[-71.2395,46.8048],[-71.2395,46.8052],[-71.2405,46.8052],[-71.2405,46.8048]]]}}
```

À moins de 100 m : un disque, une bande aux extrémités arrondies, et le rectangle agrandi de 100 m, son trou comblé :

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 100 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "values {fid, polygons:len(geometry.coordinates), rings:len(geometry.coordinates[0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
```
```mdtest-output
{fid:1,polygons:1,rings:1,km2:0.031}
{fid:2,polygons:1,rings:1,km2:0.337}
{fid:3,polygons:1,rings:1,km2:2.256}
```

Le disque est un polygone de 32 côtés (0,0312 km², contre π × 0,01 = 0,0314 pour le vrai cercle).  Le trou, d'environ
76 m sur 44 m au sol, est comblé parce que chacun de ses points se trouve à moins de 22 m de son bord.

---

À moins de 20 m, le trou est encore là, plus petit :

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 20 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "where fid == 3 | values {fid, rings:len(geometry.coordinates[0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
```
```mdtest-output
{fid:3,rings:2,km2:1.804}
```

20 m, c'est moins de la moitié des 44 m de hauteur du trou : ce qu'il en reste mesure environ 36 m sur 4,5 m (chaque côté
moins 2 × 20 m).  À partir de 22 m, il est comblé.

---

Plus loin que 300 m de la frontière : le trou, élargi de 300 m, coupe le rectangle en deux.  À 600 m, il ne reste rien :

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

Au sol, le rectangle mesure environ 1,52 km sur 1,11 km : à 300 m vers l'intérieur de ses bords, il reste 256 m au-dessus et
au-dessous du centre, et le trou, agrandi de 300 m, atteint 322 m : il reste un morceau de chaque côté du trou.  À −600 m,
plus de la moitié de la hauteur (556 m), il ne reste rien.

---

Un disque plus grossier : 4 segments par quart de cercle, 16 côtés, le sommet de fermeture, et 2 de plus là où la zone tampon
de la ligne, à 50 m, le croise (chaque entité garde sa propre zone tampon, mais la superposition coupe les courbes de toutes
les entités là où elles se croisent) :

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

Des bandes riveraines le long des 34 km de la rivière Saint-Charles, du lac Saint-Charles à l'estuaire : la bande de
100 m couvre 6,4 km², moins que 2 × 100 m × 33,9 km = 6,8 km², parce que les bandes des deux rives se chevauchent dans
les méandres, et la rivière aussi avec elle-même ; à 500 m, les méandres se comblent (28,1 km² au lieu de 33,9).  Les
segments de la rivière sont réunis en un seul MultiLineString, pour que chaque zone tampon soit un seul polygone :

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

La carte est tracée par [`scripts/maps/buffer-river.sh`](../../scripts/maps/buffer-river.sh) (`sh
doc/book-spatial/src/scripts/maps/buffer-river.sh data map.svg` à la racine du dépôt, cinq zones tampons, environ
14 s) ; la superficie de chaque bande, une zone tampon moins celle qu'elle contient : 0,68 ; 2,66 ; 3,06 ; 8,46 et 13,25 km².
