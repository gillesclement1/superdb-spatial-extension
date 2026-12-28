# geo_voronoi, geo_delaunay {#geo_voronoi-geo_delaunay}

*Opérateurs*

Construisent le pavage de Voronoï (la partie du plan plus proche de chaque point que de tout autre) et les triangles de
Delaunay

## Synopsis {#synopsis}

```
geo_voronoi <layer>, <box>, <R>
geo_delaunay <layer>, <box>
```
```
entrée: {pid: any, lon: float64, lat: float64}      (points de la couche : pid est leur tid)
geo_voronoi  sortie: {pid, geometry: Polygon}       (une cellule par point, en longitude et latitude)
geo_delaunay sortie: {pid, a, b}                     (un triangle pid, a, b par sommet)
```

Bibliothèque : `geo-voronoi.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` et
[`geo-knn.spq`](geo_knn.md)) ; `geo_prepare_knn` prépare la couche. Équivalents PostGIS : `ST_VoronoiPolygons` et
`ST_DelaunayTriangles`.

## Description {#description}

La cellule d'un point est la partie du plan plus proche de ce point que de tout autre point de la couche. Elle
correspond à la zone desservie par ce point lorsque chaque lieu est rattaché au point le plus proche à vol d'oiseau (une
école, une borne de recharge, un restaurant). Les distances sont planaires, en conique conforme de Lambert du Québec
(EPSG:32198) ; l'ajout progressif d'autres projections à `st_transform` est envisagé (voir [Projections prises en
charge](../functions/st_transform.md#supported-projections)). Des points situés au même endroit reçoivent la même
cellule.

`<box>` est l'emprise `[lon_min, lat_min, lon_max, lat_max]`. L'opérateur découpe les cellules selon le rectangle, en
coordonnées Lambert, qui contient cette emprise, afin que les cellules périphériques soient fermées. L'emprise et les
points s'expriment en longitude et en latitude : une emprise ou un point situé hors de [-180, 180] × [-90, 90], par
exemple en coordonnées projetées en mètres, produit une erreur qui désigne la valeur en cause (convertissez-les d'abord
avec [st_transform](../functions/st_transform.md)). Un `<R>` positif limite chaque cellule au carré de 2 R mètres de
côté centré sur son point. On obtient ainsi la zone située à moins de R du point, et le volume de calcul demeure borné
là où les points sont clairsemés. Avec `<R>` = 0, aucune limite ne s'applique.

L'opérateur démontre l'exactitude de chaque cellule ; le résultat n'est jamais une approximation :
1. les sommets d'une cellule sont les centres des cercles qui passent par le point et par deux voisins, et qui ne
   contiennent aucun autre point. L'opérateur prend pour point de départ les 16 plus proches voisins (`geo_knn`) et des
   images miroirs du point par rapport aux côtés du rectangle (et du carré de R). Il découpe chaque médiatrice par
   toutes les autres ; les extrémités des segments restants sont les sommets (O(k²) pour k voisins) ;
2. la cellule est exacte lorsqu'elle se trouve à moins de la moitié de la distance du 16e voisin : aucun point plus
   éloigné ne peut alors la recouper ;
3. sinon (pour un point situé en périphérie d'un agrégat, dont la cellule est étendue), l'opérateur effectue jusqu'à
   5 passes. À chaque passe, les points situés à l'intérieur du cercle d'un sommet, les seuls qui puissent recouper la
   cellule, sont ajoutés aux voisins par groupes de 48, jusqu'à ce qu'aucun ne la recoupe.

Si l'exactitude d'une cellule n'est pas démontrée après 5 passes, l'opérateur produit une erreur, et jamais une
cellule inexacte. Les
tests vérifient chaque sommet par rapport à tous les points, et ils vérifient que les cellules pavent le rectangle
sans interstice ni chevauchement ; les cellules concordent avec celles de GEOS à 10⁻⁶ de la superficie près.

`geo_delaunay` renvoie les triangles formés d'un point et de deux voisins dont les cellules se rencontrent en un
sommet situé à l'intérieur du rectangle ; il omet donc un triangle dont le centre du cercle circonscrit se trouve à
l'extérieur. Chaque triangle est émis une fois par sommet.

Différences avec PostGIS : `ST_DelaunayTriangles` renvoie la triangulation complète des points. `geo_delaunay`, lui,
omet les triangles dont le centre du cercle circonscrit se trouve hors du rectangle (souvent des triangles minces le
long de l'enveloppe convexe), ainsi que ceux des cellules dont l'exactitude n'est pas démontrée. Ses triangles peuvent
donc laisser des interstices près du bord de la couche.

## Exemples {#examples}

---

```mdtest-input lieux.json
{"tid":1,"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118}
{"tid":2,"nom":"Parlement","lon":-71.2141,"lat":46.8087}
{"tid":3,"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173}
{"tid":4,"nom":"Musée des beaux-arts","lon":-71.2245,"lat":46.8008}
{"tid":5,"nom":"Université Laval","lon":-71.2757,"lat":46.7818}
{"tid":6,"nom":"Aéroport","lon":-71.3933,"lat":46.7911}
```

Créez une base de données et préparez les lieux comme couche `lieux` :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
```
```mdtest-output
```

---

La requête suivante calcule la cellule de chaque lieu dans une emprise qui englobe Québec, avec son nombre de sommets
et sa superficie en km² :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -s -c "
  from lieux | values {pid:tid, lon, lat}
  | geo_voronoi 'lieux', [-71.45, 46.75, -71.15, 46.85], 0
  | values {pid, sommets:len(geometry.coordinates[0]) - 1, km2:round(st_area(geometry) / 10000.0) / 100.0} | sort pid"
```
```mdtest-output
{pid:1,sommets:5,km2:31.23}
{pid:2,sommets:3,km2:2.16}
{pid:3,sommets:6,km2:36.7}
{pid:4,sommets:5,km2:32.52}
{pid:5,sommets:5,km2:66.89}
{pid:6,sommets:4,km2:110.43}
```

Les six superficies totalisent 279,93 km², soit la superficie du rectangle (environ 23,3 km sur 12,0 km en Lambert) :
les cellules pavent bien le rectangle. Les cellules des lieux périphériques, l'Aéroport et l'Université, sont
limitées par le bord du rectangle ; leurs superficies dépendent donc autant de l'emprise que des lieux.

---

Le même calcul, en limitant chaque cellule à 1 km autour de son lieu (au plus un carré de 4 km²) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -s -c "
  from lieux | values {pid:tid, lon, lat}
  | geo_voronoi 'lieux', [-71.45, 46.75, -71.15, 46.85], 1000
  | values {pid, km2:round(st_area(geometry) / 10000.0) / 100.0} | sort pid"
```
```mdtest-output
{pid:1,km2:2.28}
{pid:2,km2:1.62}
{pid:3,km2:2.58}
{pid:4,km2:3.33}
{pid:5,km2:4.01}
{pid:6,km2:4.01}
```

L'Université et l'Aéroport, situés à plus de 4 km de tout autre lieu, conservent le carré entier. Celui-ci mesure
4,01 km² plutôt que 4, car il est tracé en mètres Lambert, et le facteur d'échelle de la projection vaut ici 0,9985.

---

Les triangles de Delaunay, chacun affiché une fois :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -s -c "
  from lieux | values {pid:tid, lon, lat}
  | geo_delaunay 'lieux', [-71.45, 46.75, -71.15, 46.85]
  | values [unnest [pid, a, b] | sort this] | values {a:this[0], b:this[1], c:this[2]} | sort a, b, c | uniq"
```
```mdtest-output
{a:1,b:2,c:3}
{a:1,b:2,c:4}
{a:2,b:3,c:4}
{a:3,b:4,c:5}
```

L'Aéroport (6) n'appartient à aucun triangle. La triangulation des six lieux par GEOS en contient un cinquième,
3–5–6, mais le centre de son cercle circonscrit se trouve au nord du rectangle : `geo_delaunay` l'omet donc (voir les
différences plus haut).

## Usages courants {#common-uses}

![Carte du Bas-Saint-Laurent : la zone la plus proche de chacun de ses 8 hôpitaux généraux publics, découpée par la partie terrestre de la région et ombrée selon la superficie, de 1 911 km² (Trois-Pistoles) à 6 819 km² (Amqui)](../../images/maps/hospitals-bas-saint-laurent.svg)

<small>Données : Fichiers cartographiques M02 des installations et établissements, ministère de la Santé, de la Prévention et des Aînés (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : noms affichés pour les installations des établissements publics seulement.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

La carte montre, à vol d'oiseau, la zone la plus proche de chaque hôpital général public du Bas-Saint-Laurent. La zone
de la vallée de la Matapédia, autour d'Amqui, est de loin la plus grande (6 819 km²) : plus de trois fois celle de
Trois-Pistoles. La partie terrestre de la région, c'est-à-dire la région privée de sa partie située dans l'estuaire,
sert à découper les cellules : une différence, puis une intersection avec [geo_overlay](../multi-step/geo_overlay.md).
Les cellules reposent sur des distances en ligne droite en conique conforme de Lambert du Québec. Ce ne sont donc pas
des aires de desserte par la route ni selon le temps de déplacement, que `geo_voronoi` ne calcule pas.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -o ~/h.bsup -c "sort name | values {name, lon, lat} | aggregate a:=collect(this)
  | unnest i:=_st_range(len(a)) with a | values {tid:i + 1, name:a[i].name, lon:a[i].lon, lat:a[i].lat}" ../../../../data/msss/bas-saint-laurent.jsonl
super db init -q ~/hlake
for t in "key geo_knn_points" "key geo_knn_counts" "tid hosp"; do super db -attach ~/hlake create -q -orderby $t; done
super db -attach ~/hlake load -q -use hosp ~/h.bsup
super db -attach ~/hlake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from hosp | values {layer:'hosp', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/hlake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -o ~/cells.bsup -c "
  from hosp | values {pid:tid, lon, lat} | geo_voronoi 'hosp', [-71.0, 46.5, -65.0, 49.8], 0 | values {fid:pid, geometry}"
super -o ~/reg.bsup -c "values {fid:1, geometry}" ../../../../data/sda/bas-saint-laurent-region.jsonl
super -o ~/est.bsup -c "where region == '01' and water | values {fid, geometry}" ../../../../data/sda/bas-saint-laurent.jsonl
sh ../scripts/geo-overlay.sh difference ~/reg.bsup ~/est.bsup ~/land.bsup 2> /dev/null
super -o ~/land1.bsup -c "values {fid:1, geometry}" ~/land.bsup
sh ../scripts/geo-overlay.sh intersection ~/cells.bsup ~/land1.bsup ~/zones.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/zones.bsup' | values {...this, side:'z'} | join (from '$HOME/h.bsup') as {z, h} on z.a == h.tid
  | values {name:h.name, km2:round(st_area(z.geometry) / 1e6)} | sort -r km2"
```
```mdtest-output
{name:"HÔPITAL D'AMQUI",km2:6819.}
{name:"HÔPITAL DE NOTRE-DAME-DU-LAC",km2:3792.}
{name:"HÔPITAL DE MATANE",km2:2687.}
{name:"HÔPITAL RÉGIONAL DE RIMOUSKI",km2:2613.}
{name:"CENTRE HOSPITALIER RÉGIONAL DU GRAND-PORTAGE",km2:2611.}
{name:"CENTRE DE SANTÉ ET DE SERVICES SOCIAUX DE LA MITIS",km2:2089.}
{name:"HÔPITAL NOTRE-DAME-DE-FATIMA",km2:2081.}
{name:"CENTRE MULTISERVICES DE SANTÉ ET DE SERVICES SOCIAUX DE TROIS-PISTOLES",km2:1911.}
```

Le script [`scripts/maps/voronoi-hospitals.sh`](../../scripts/maps/voronoi-hospitals.sh) produit la carte (`sh
doc/book-spatial/src/scripts/maps/voronoi-hospitals.sh data map.svg` à la racine du dépôt) à partir des extraits
que [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) écrit dans `data/`.

---

![Carte du sud du Québec : les 139 triangles de Delaunay des 81 stations météo de la carte de krigeage, tracés en contour : de petits triangles autour de Montréal et de Québec, où les stations sont denses ; de longs triangles minces à travers le nord vide et le golfe](../../images/maps/stations-delaunay-july.svg)

<small>Source des données : Environnement et Changement climatique Canada (API GeoMet du SMC, climate-monthly). Contient de l'information sous la licence d'utilisation finale du serveur de données d'Environnement et Changement climatique Canada (https://github.com/ECCC-MSC/open-data/blob/master/docs/licence/readme_fr.md). Consulté le 2026-12-25. Modifications : les stations qui ont des moyennes mensuelles pour juillet 2026, les stations situées au même endroit comptées une fois. Environnement et Changement climatique Canada n'approuve pas ce produit.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

**geo_delaunay : triangulation des stations météorologiques.** Les 81 stations de la carte de
[geo_krige](geo_krige.md#common-uses) (moyennes mensuelles de juillet 2026, au sud de 50° N) produisent 139 triangles de
Delaunay. De petits triangles autour de Montréal et de Québec montrent où les stations sont denses. Les longs triangles
minces du nord et du golfe relient des stations distantes de centaines de kilomètres : ils révèlent la rareté des
mesures dans ces zones. La carte de krigeage laisse d'ailleurs ces zones en blanc, car son erreur type y dépasse 1,5 °C.
La requête suivante affiche les triangles, chacun une fois, puis leur nombre selon la longueur de leur plus long côté :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -o ~/st.bsup -c "where days >= 20 and lat < 50.0 | aggregate v:=avg(t), sid:=min(sid) by lon, lat | sort sid
  | aggregate a:=collect({sid, lon, lat, v}) | unnest i:=_st_range(len(a)) with a | values {tid:i + 1, lon:a[i].lon, lat:a[i].lat, v:a[i].v}" ../../../../data/eccc/stations-2026-07.jsonl
super db init -q ~/tlake
for t in "key geo_knn_points" "key geo_knn_counts" "tid st"; do super db -attach ~/tlake create -q -orderby $t; done
super db -attach ~/tlake load -q -use st ~/st.bsup
super db -attach ~/tlake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from st | values {layer:'st', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/tlake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -o ~/tri.bsup -c "
  from st | values {pid:tid, lon, lat} | geo_delaunay 'st', [-80.0, 44.5, -57.0, 50.5]
  | values [unnest [pid, a, b] | sort this] | sort this | uniq"
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '$HOME/tri.bsup' | aggregate a:=collect(this) | unnest i:=_st_range(len(a)) with a | values {t:i, c:a[i]}
  | unnest c with t | values {t, tid:this.c} | values {...this, side:'t'}
  | join (from '$HOME/st.bsup') as {x, s} on x.tid == s.tid
  | sort x.t, s.tid | aggregate p:=collect([s.lon, s.lat]) by t:=x.t
  | values {km:greatest(geo_geodesic(p[0][0], p[0][1], p[1][0], p[1][1]), geo_geodesic(p[1][0], p[1][1], p[2][0], p[2][1]),
                        geo_geodesic(p[2][0], p[2][1], p[0][0], p[0][1])) / 1000.0}
  | aggregate triangles:=count() by longest_side:=km < 50.0 ? '1. under 50 km' : km < 150.0 ? '2. 50 to 150 km' : '3. 150 km or more'
  | sort longest_side"
```
```mdtest-output
{longest_side:"1. under 50 km",triangles:34}
{longest_side:"2. 50 to 150 km",triangles:72}
{longest_side:"3. 150 km or more",triangles:33}
```

Un tiers des triangles ont un côté de 150 km ou plus : dans ces zones, une estimation entre les stations repose sur
des points éloignés les uns des autres.

Le script [`scripts/maps/delaunay-stations.sh`](../../scripts/maps/delaunay-stations.sh) produit la carte (`sh
doc/book-spatial/src/scripts/maps/delaunay-stations.sh data map.svg` à la racine du dépôt) à partir de l'extrait
que [`scripts/maps/fetch.sh`](../../scripts/maps/fetch.sh) écrit dans `data/eccc`.
