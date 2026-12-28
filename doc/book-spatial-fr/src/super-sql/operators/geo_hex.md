# geo_hex_bin {#geo_hex_bin}

*Opérateur et fonctions*

Découpe le territoire en hexagones selon une grille fixe, définie dans la projection conique conforme de Lambert du
Québec, et dénombre les points contenus dans chacun d'eux

## Synopsis {#synopsis}

```
geo_hex_bin <s>
```
```
entrée: {lon: float64, lat: float64, ...}                       (points WGS 84)
sortie: {s: float64, id: string, c: int64, r: int64, n: int64,
         lon: float64, lat: float64, geometry: Polygon}         (une ligne par hexagone qui contient des points)
```

| Fonction | Renvoie |
|---|---|
| `geo_hex_cell(lon, lat, s)` | `{s, id, c, r}` : l'hexagone d'un point |
| `geo_hex_center(c, r, s)` | `[lon, lat]` : le centre d'un hexagone |
| `geo_hex_polygon(c, r, s)` | le contour d'un hexagone, un Polygon (typé) en longitude et en latitude |

Bibliothèque : `geo-hex.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` et `st-extra.spq`). Équivalents
PostGIS : `ST_HexagonGrid` et `ST_Hexagon`, suivies d'une jointure et d'un dénombrement des points ; pour une grille
mondiale, `latLngToCell` de H3.

## Description {#description}

Les hexagones sont orientés pointe vers le haut et ont une superficie de `<s>` km². Leur grille est définie dans la
projection conique conforme de Lambert du Québec (EPSG:32198, voir [Projections](../functions/st_transform.md)).
D'autres projections seront ajoutées progressivement à `st_transform` (voir [Projections prises en
charge](../functions/st_transform.md#supported-projections)).

Cette projection est conforme, et non équivalente : la superficie au sol d'un hexagone varie donc avec la latitude.
Elle vaut exactement `<s>` km² à 46° N et à 60° N (les parallèles standards), 0,4 % de moins à 45° N, jusqu'à 1,5 %
de plus vers 53° N et 1,1 % de moins à 62° N (facteur d'échelle surfacique d'EPSG:32198 selon PROJ). La grille a pour
origine le point (0 ; 0) de la projection. Un hexagone garde donc son `id` d'une exécution à l'autre, et toutes les
couches regroupées à la même taille partagent les mêmes hexagones.

Soit a = √(2 s / 3√3) le côté de l'hexagone. Les colonnes sont espacées de a√3, les rangées de 1,5 a, et les rangées
impaires sont décalées d'une demi-colonne. L'hexagone de la colonne `c` et de la rangée `r` a pour centre (c a√3 + (r
impaire ? a√3/2 : 0) ; 1,5 a r), en mètres de la projection, et pour `id` la chaîne `"c_r"`. Chaque point est attribué à
l'hexagone dont le centre est le plus proche, c'est-à-dire celui qui le contient.

`geo_hex_bin` dénombre les points de chaque hexagone. Pour compter par catégorie ou additionner une valeur, appelez
plutôt `geo_hex_cell`, puis agrégez :

```
values {h:geo_hex_cell(lon, lat, 1), categorie} | aggregate n:=count() by c:=h.c, r:=h.r, categorie
```

Les hexagones ne sont qu'un pavage parmi d'autres. [geo_scan](geo_scan.md) renvoie les cellules d'une grille carrée
ou hexagonale situées dans des polygones (conversion en mode matriciel), et [geo_voronoi](geo_voronoi.md) construit
les cellules de Voronoï et les triangles de Delaunay d'un ensemble de points.

## Exemples {#examples}

---

```mdtest-input pts.json
{"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118}
{"nom":"Parlement","lon":-71.2141,"lat":46.8087}
{"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173}
{"nom":"Université Laval","lon":-71.2757,"lat":46.7818}
{"nom":"Aéroport","lon":-71.3933,"lat":46.7911}
```

Trouvons l'hexagone de 1 km² qui contient un point :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "values geo_hex_cell(-71.2056, 46.8118, 1)"
```
```mdtest-output
{s:1.,id:"-192_340",c:-192,r:340}
```

---

Regroupons cinq lieux de la ville de Québec en hexagones de 1 km², puis de 25 km² :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  geo_hex_bin 1 | values {id, n} | sort -r n, id" ~/pts.json
```
```mdtest-output
{id:"-192_340",n:2}
{id:"-206_339",n:1}
{id:"-197_337",n:1}
{id:"-193_341",n:1}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  geo_hex_bin 25 | values {id, n} | sort -r n, id" ~/pts.json
```
```mdtest-output
{id:"-38_68",n:3}
{id:"-41_68",n:1}
{id:"-40_67",n:1}
```

À 1 km², le Château Frontenac et le Parlement, distants de 730 m, partagent l'hexagone `-192_340`, alors que la Gare du
Palais, à 880 m du Château, se trouve dans un autre. À 25 km², les trois partagent `-38_68`. Les deux grilles ne
s'emboîtent pas : un hexagone de 25 km² ne se compose pas d'hexagones de 1 km². On ne peut donc pas additionner les
dénombrements d'une taille pour obtenir ceux de l'autre.

---

Calculons le centre d'un hexagone, puis la superficie de son contour sur l'ellipsoïde, en km² :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  values geo_hex_center(-192, 340, 1) | values [round(this[0] * 10000) / 10000, round(this[1] * 10000) / 10000]"
```
```mdtest-output
[-71.2079,46.808]
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  values round(st_area(geo_hex_polygon(-192, 340, 1)) / 1000) / 1000"
```
```mdtest-output
1.003
```

On obtient 1,003, et non 1 : à 46,8° N, entre les parallèles standards, le facteur d'échelle de la projection vaut
0,9985. Un hexagone y couvre donc une superficie au sol supérieure de 0,3 %.

## Usages courants {#common-uses}

![Carte de l'île de Montréal : les commerces d'OpenStreetMap comptés en hexagones de 0,25 km², plus foncés au centre-ville, le long du Plateau et de Rosemont, et aux centres commerciaux de l'Ouest-de-l'Île](../../images/maps/shops-hex-montreal.svg)

<small>Données cartographiques d'OpenStreetMap, © les contributeurs d'OpenStreetMap, disponibles sous la licence Open Database License (ODbL) 1.0 — https://www.openstreetmap.org/copyright. Extraites le 2026-12-25. Le jeu de données dérivé dans `data/osm/` est sous licence ODbL 1.0 (https://opendatacommons.org/licenses/odbl/1-0/).</small><br>
<small>Limites administratives : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

Les 7 670 commerces d'OpenStreetMap de la région de Montréal se répartissent dans 803 hexagones de 0,25 km². Les 80
hexagones qui comptent 25 commerces ou plus en regroupent la moitié. L'hexagone le plus dense se trouve au centre-ville,
autour de la rue Sainte-Catherine (190 commerces). Suivent Jean-Talon et la Plaza Saint-Hubert (137), puis un centre
commercial de Pointe-Claire (129). Les dénombrements du répertoire `data/osm/` ont été produits avec `geo_hex_bin 0.25`,
à partir des commerces situés dans une municipalité de la région (`st_contains`). Le fichier ne conserve que les
dénombrements, et aucun commerce individuel. Une densité par noyau des mêmes commerces place la Plaza Saint-Hubert
devant le centre-ville : les deux méthodes opèrent à des échelles différentes (voir [Dénombrement par hexagones ou
densité par noyau ?](geo_kde.md#counts-in-hexagons-or-a-kernel-density)). Affichons les trois hexagones les plus denses
et leurs centres :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -s -c "
  sort -r n, c, r | head 3
  | values {c, r, n, centre:[unnest geo_hex_center(c, r, 0.25) | values round(this * 1000) / 1000]}" ../../../../data/osm/montreal-shops-hex.jsonl
```
```mdtest-output
{c:-738,r:390,n:190,centre:[-73.572,45.502]}
{c:-743,r:399,n:137,centre:[-73.607,45.538]}
{c:-776,r:384,n:129,centre:[-73.83,45.464]}
```

Le script [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) recalcule les dénombrements à partir
de la requête Overpass de `data/osm/montreal-shops.overpassql`. Le script
[`scripts/maps/hex-shops.sh`](../../scripts/maps/hex-shops.sh) produit la carte, et `geo_hex_polygon` fournit le contour
de chaque hexagone ; lancez `sh doc/book-spatial/src/scripts/maps/hex-shops.sh data map.svg` à la racine du dépôt.
