# geo_mean_center, geo_std_distance, geo_std_ellipse {#geo_mean_center-geo_std_distance-geo_std_ellipse}

*Opérateurs*

Le centre d'un ensemble de points, sa dispersion (distance standard) et sa direction (ellipse de l'écart type)

## Synopsis {#synopsis}

```
geo_mean_center <srid>
geo_std_distance <srid>
geo_std_ellipse <srid>
```
```
entrée:            {g: any, lon: float64, lat: float64, w: float64}     (g un groupe, w un poids >= 0)
geo_mean_center:   {g, n, w_sum, x, y, lon, lat}
geo_std_distance:  {g, n, x, y, lon, lat, sdd, area}
geo_std_ellipse:   {g, n, x, y, lon, lat, sigma_x, sigma_y, theta, major: "x" | "y", area, eccentricity,
                    geometry: Polygon}
```

Bibliothèque : `geo-points.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` et
`geo-stats.spq`).  Équivalents dans R : `aspace::calc_mnc`, `calc_sdd` et `calc_sde` (avec `weighted = TRUE`
et les poids), sur des coordonnées projetées.  PostGIS offre `ST_Centroid` d'une collection (sans poids), rien pour
la dispersion.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `x`, `y`, `sdd`, `sigma_x`, `sigma_y` : les unités de `<srid>` (des mètres dans une projection comme 32198) ; `area` : leur carré ; `theta` : degrés, sens horaire ; `lon`, `lat` : degrés |
| Hypothèse sur les coordonnées | points en longitude et latitude, calculés dans le plan de `<srid>`, un code EPSG de [st_transform](../functions/st_transform.md) (4326 pour garder les degrés tels quels) ; WGS 84 et NAD83 sont pris pour un même référentiel géodésique |
| Cas limites | moins de 3 points, ou des poids dont la somme vaut 2 ou moins : une erreur pour le groupe ; un poids absent, null, négatif ou non numérique, ou une coordonnée null, NaN ou non numérique : une erreur pour la ligne ; `Σx'y'` nul avec `Σx'² < Σy'²` : `theta` vaut 90 |
| Limites | sur toute une province, l'échelle de la projection varie jusqu'à 1 % : la dispersion est celle de la carte ; les dénominateurs `Σw - 2` et le √2 de l'ellipse sont ceux d'aspace et de CrimeStat, pas ceux d'ArcGIS |
| Voir aussi | [geo_kde](geo_kde.md), [st_geometricmedian](../functions/st_points.md), [Semis de points](../statistiques/points.md) |

## Description {#description}

Les trois opérateurs donnent une ligne par groupe `g` (donnez le même `g` à chaque ligne pour un seul résultat), chaque
point comptant avec son poids `w` (1.0 s'il n'y en a pas).  Ils travaillent dans le plan du SRC projeté `<srid>`, un code
EPSG de [st_transform](../functions/st_transform.md) (32198 pour la conique conforme de Lambert du Québec, un fuseau UTM
ou MTM ; 4326 pour garder les degrés tels quels) ; `x` et `y` sont dans ce SRC, `lon` et `lat` donnent le même point en
degrés.  La projection prend WGS 84 et NAD83 pour un même référentiel géodésique, comme st_transform : PROJ, qui décale
WGS 84 vers NAD83 d'environ 25 cm au Québec, donne les mêmes coordonnées à partir de NAD83 (EPSG:4269).  Sur toute une
province, l'échelle de la projection varie jusqu'à 1 % : la dispersion est celle de la carte.

- **`geo_mean_center`** : la moyenne pondérée des coordonnées.
- **`geo_std_distance`** : le rayon `sdd = sqrt(Σ w d² / (Σ w - 2))` autour du centre pondéré (`d` la
  distance à celui-ci), et l'aire de ce cercle, π sdd².
- **`geo_std_ellipse`** : les axes de la dispersion, d'après aspace (l'ellipse de Yuill, telle que la calcule CrimeStat) :
  avec `x'` et `y'` les écarts au centre, `tan θ = (Σx'² - Σy'² + sqrt((Σx'² - Σy'²)² + 4 (Σx'y')²)) / (2
  Σx'y')` (θ en degrés, de 0 à 180), puis `sigma_x = √2 sqrt((Σx'² cos²θ - 2 Σx'y' sin θ cos θ + Σy'² sin²θ) / (Σw
  - 2))` et `sigma_y` de même ; `theta` est l'angle d'aspace (sens horaire, en degrés), `major` l'axe le plus long,
  `area` vaut π sigma_x sigma_y.  `geometry` est le contour d'aspace (360 positions, tourné de 90 - θ degrés), ramené en
  longitude et latitude, la dernière position rendue égale à la première.

Les dénominateurs `Σw - 2` (n - 2 sans poids) et le √2 de l'ellipse sont des choix d'aspace et de CrimeStat ;
ArcGIS divise par n et n'a pas de √2 : pour comparer, multipliez par `sqrt((n - 2) / n)` et divisez sigma par √2.  Moins
de 3 points, ou des poids dont la somme vaut 2 ou moins, donnent une erreur pour le groupe ; un poids absent, null, négatif
ou non numérique, une coordonnée null, NaN ou non numérique (une longitude en texte), une erreur pour la ligne.  Quand
`Σx'y'` vaut 0 et que `Σx'² < Σy'²`, tan θ vaut 0 / 0 : aspace échoue, ici θ vaut 90.

## Exemples {#examples}

---

```mdtest-input lieux.json
{"tid":1,"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118,"w":3}
{"tid":2,"nom":"Parlement","lon":-71.2141,"lat":46.8087,"w":2}
{"tid":3,"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173,"w":2}
{"tid":4,"nom":"Musée des beaux-arts","lon":-71.2245,"lat":46.8008,"w":1}
{"tid":5,"nom":"Université Laval","lon":-71.2757,"lat":46.7818,"w":5}
{"tid":6,"nom":"Aéroport","lon":-71.3933,"lat":46.7911,"w":1}
{"tid":7,"nom":"Limoilou","lon":-71.2280,"lat":46.8300,"w":2}
{"tid":8,"nom":"Sainte-Foy","lon":-71.2900,"lat":46.7700,"w":2}
{"tid":9,"nom":"Charlesbourg","lon":-71.2700,"lat":46.8600,"w":2}
{"tid":10,"nom":"Beauport","lon":-71.1900,"lat":46.8600,"w":2}
{"tid":11,"nom":"Lévis","lon":-71.1800,"lat":46.8000,"w":3}
{"tid":12,"nom":"Saint-Augustin","lon":-71.4500,"lat":46.7400,"w":1}
```

Douze lieux de Québec et leurs poids (par exemple des visiteurs) : le centre, sans pondération puis pondéré, dans la
conique conforme de Lambert du Québec :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:'unweighted', lon, lat, w:1.0}, {g:'weighted', lon, lat, w:w * 1.0} | geo_mean_center 32198 | values {g, n, w_sum, x:round(x), y:round(y), lon:round(lon * 1e5) / 1e5, lat:round(lat * 1e5) / 1e5}" ~/lieux.json
```
```mdtest-output
{g:"unweighted",n:12,w_sum:12.,x:-210393.,y:316338.,lon:-71.2613,lat:46.80599}
{g:"weighted",n:12,w_sum:26.,x:-209284.,y:316351.,lon:-71.24676,lat:46.80649}
```

---

La distance standard et l'ellipse :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat, w:1.0} | geo_std_distance 32198 | values {sdd:round(sdd), km2:round(area / 1e4) / 100}" ~/lieux.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat, w:1.0} | geo_std_ellipse 32198 | values {sigma_x:round(sigma_x), sigma_y:round(sigma_y), theta:round(theta * 10) / 10, major, km2:round(area / 1e4) / 100, vertices:len(geometry.coordinates[0])}" ~/lieux.json
```
```mdtest-output
{sdd:7761.,km2:189.21}
{sigma_x:3995.,sigma_y:10223.,theta:66.8,major:"y",km2:128.29,vertices:360}
```

R donne les mêmes nombres avec `calc_sdd(points = xy)` et `calc_sde(points = xy)`, `xy` étant les coordonnées projetées
par `sf::st_transform(…, 32198)` à partir de NAD83 (sdd 7 760,73 m ; sigma 3 994,66 et 10 222,56 m, θ 66,83°).  Le grand
axe (`sigma_y`, tourné de 66,8° dans le sens horaire à partir du nord) suit le fleuve, de Saint-Augustin à Beauport : les
lieux sont deux fois et demie plus dispersés le long du fleuve qu'en travers.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de la Capitale-Nationale : les écoles publiques de langue française de ses cinq centres de services scolaires, avec le centre moyen et l'ellipse de l'écart type de chacun ; l'ellipse de Charlevoix s'étire sur 62 km le long du fleuve, celles de Québec sont petites et se chevauchent, montrées dans un encart](../../images/maps/schools-ellipses-capitale-nationale.svg)

<small>Données : Localisation des établissements d'enseignement du réseau scolaire au Québec, ministère de l'Éducation et ministère de l'Enseignement supérieur (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : emplacement et ordre d'enseignement seulement ; les territoires des centres de services scolaires proviennent du même service.</small>

Les écoles de chaque centre de services scolaires de la Capitale-Nationale (publiques, de langue française, du préscolaire
au secondaire) : les trois centres de Québec ont de petites ellipses qui se chevauchent, à l'image du quadrillage des
quartiers de la ville ; celles de Portneuf et de Charlevoix s'étirent sur des dizaines de kilomètres, et celle de
Charlevoix longe le fleuve (θ 44°, 62 km sur 20 km), là où se trouvent ses villages.  Une école appartient au centre dont
le territoire la contient (`st_contains`) ; l'ellipse est tracée sur une largeur de deux sigma, sa `geometry` telle
quelle.  La requête de la carte, sur les extraits de `data/` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  from '../../../../data/meq/capitale-nationale.jsonl' | values {...this, side:'s'}
  | join (from '../../../../data/meq/css-capitale-nationale.jsonl') as {s, c} on true
  | where st_contains(c.geometry, st_point(s.lon, s.lat))
  | values {g:c.name, lon:s.lon, lat:s.lat, w:1.0} | geo_std_ellipse 32198
  | values {css:g, n, sx_km:round(sigma_x / 100) / 10, sy_km:round(sigma_y / 100) / 10, theta:round(theta)} | sort css"
```
```mdtest-output
{css:"CSS de Charlevoix",n:15,sx_km:9.8,sy_km:31.2,theta:44.}
{css:"CSS de Portneuf",n:29,sx_km:15.,sy_km:19.,theta:109.}
{css:"CSS de la Capitale",n:73,sx_km:3.1,sy_km:11.2,theta:104.}
{css:"CSS des Découvreurs",n:38,sx_km:3.3,sy_km:5.5,theta:82.}
{css:"CSS des Premières-Seigneuries",n:75,sx_km:7.,sy_km:15.7,theta:61.}
```

La carte est tracée par [`scripts/maps/ellipse-schools.sh`](../../scripts/maps/ellipse-schools.sh) (`sh
doc/book-spatial/src/scripts/maps/ellipse-schools.sh data map.svg` à la racine du dépôt), à partir des extraits que
[`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) écrit dans `data/`.

Employez ces opérateurs pour résumer où se trouve un ensemble de points et à quel point il est dispersé : le centre des
bornes de recharge d'une ville, et s'il se déplace d'une année à l'autre.  Le centre moyen est un point ; la distance
standard, un rayon (environ deux tiers des points s'y trouvent quand ils sont répartis uniformément) ; l'ellipse donne en
plus la direction de la dispersion.

```mdtest-input bornes.json
{"id":1,"year":2020,"lon":-71.29,"lat":46.81}
{"id":2,"year":2020,"lon":-71.23,"lat":46.82}
{"id":3,"year":2020,"lon":-71.21,"lat":46.84}
{"id":4,"year":2020,"lon":-71.33,"lat":46.78}
{"id":5,"year":2020,"lon":-71.25,"lat":46.86}
{"id":6,"year":2024,"lon":-71.18,"lat":46.80}
{"id":7,"year":2024,"lon":-71.17,"lat":46.76}
{"id":8,"year":2024,"lon":-71.24,"lat":46.74}
{"id":9,"year":2024,"lon":-71.14,"lat":46.79}
{"id":10,"year":2024,"lon":-71.29,"lat":46.81}
```
```mdtest-input munis.json
{"id":1,"name":"Saint-Georges","pop":32000,"sites":32,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.1],[-70.9,46.1],[-70.9,46.2],[-71.0,46.2],[-71.0,46.1]]]}}
{"id":2,"name":"Saint-Benoît-Labre","pop":1800,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.1],[-70.8,46.1],[-70.8,46.2],[-70.9,46.2],[-70.9,46.1]]]}}
{"id":3,"name":"Saint-Théophile","pop":700,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.1],[-70.7,46.1],[-70.7,46.2],[-70.8,46.2],[-70.8,46.1]]]}}
{"id":4,"name":"Saint-Gédéon-de-Beauce","pop":2300,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.1],[-70.6,46.1],[-70.6,46.2],[-70.7,46.2],[-70.7,46.1]]]}}
{"id":5,"name":"Beauceville","pop":10000,"sites":11,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.2],[-70.9,46.2],[-70.9,46.3],[-71.0,46.3],[-71.0,46.2]]]}}
{"id":6,"name":"Saint-Odilon-de-Cranbourne","pop":1500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.2],[-70.8,46.2],[-70.8,46.3],[-70.9,46.3],[-70.9,46.2]]]}}
{"id":7,"name":"Saint-Côme–Linière","pop":3200,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.2],[-70.7,46.2],[-70.7,46.3],[-70.8,46.3],[-70.8,46.2]]]}}
{"id":8,"name":"Saint-Martin","pop":2500,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.2],[-70.6,46.2],[-70.6,46.3],[-70.7,46.3],[-70.7,46.2]]]}}
{"id":9,"name":"Saint-Joseph-de-Beauce","pop":4800,"sites":15,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.3],[-70.9,46.3],[-70.9,46.4],[-71.0,46.4],[-71.0,46.3]]]}}
{"id":10,"name":"Saint-Frédéric","pop":1000,"sites":3,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.3],[-70.8,46.3],[-70.8,46.4],[-70.9,46.4],[-70.9,46.3]]]}}
{"id":11,"name":"Tring-Jonction","pop":1400,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.3],[-70.7,46.3],[-70.7,46.4],[-70.8,46.4],[-70.8,46.3]]]}}
{"id":12,"name":"Saint-Évariste-de-Forsyth","pop":1900,"sites":2,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.3],[-70.6,46.3],[-70.6,46.4],[-70.7,46.4],[-70.7,46.3]]]}}
{"id":13,"name":"Sainte-Marie","pop":13000,"sites":49,"geometry":{"type":"Polygon","coordinates":[[[-71.0,46.4],[-70.9,46.4],[-70.9,46.5],[-71.0,46.5],[-71.0,46.4]]]}}
{"id":14,"name":"Vallée-Jonction","pop":1900,"sites":6,"geometry":{"type":"Polygon","coordinates":[[[-70.9,46.4],[-70.8,46.4],[-70.8,46.5],[-70.9,46.5],[-70.9,46.4]]]}}
{"id":15,"name":"Saint-Elzéar","pop":2400,"sites":4,"geometry":{"type":"Polygon","coordinates":[[[-70.8,46.4],[-70.7,46.4],[-70.7,46.5],[-70.8,46.5],[-70.8,46.4]]]}}
{"id":16,"name":"Lac-Poulin","pop":600,"sites":1,"geometry":{"type":"Polygon","coordinates":[[[-70.7,46.4],[-70.6,46.4],[-70.6,46.5],[-70.7,46.5],[-70.7,46.4]]]}}
```

---

**Où est le centre des bornes de recharge, d'une année à l'autre?**  Un groupe par année (des bornes inventées à Québec et
à Lévis) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/bornes.json' | values {g:year, lon, lat, w:1.0} | geo_mean_center 32198 | values {year:g, n, lon:round(lon * 1000) / 1000, lat:round(lat * 1000) / 1000} | sort year"
```
```mdtest-output
{year:2020,n:5,lon:-71.262,lat:46.822}
{year:2024,n:5,lon:-71.204,lat:46.78}
```

Le centre se déplace vers le sud-est : les bornes de 2024 sont sur la rive sud.

---

**Le centre de population de la Beauce**, chaque municipalité au centre de son carré, pondérée par sa population :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/munis.json' | values {g:'Beauce', lon:geometry.coordinates[0][0][0] + 0.05, lat:geometry.coordinates[0][0][1] + 0.05, w:pop * 1.0} | geo_mean_center 32198 | values {n, lon:round(lon * 1000) / 1000, lat:round(lat * 1000) / 1000}"
```
```mdtest-output
{n:16,lon:-70.896,lat:46.26}
```

Saint-Georges (32 000 habitants, dans le coin sud-ouest) pèse le plus : le centre tombe au sud-ouest du milieu de la
grille (-70,8 ; 46,3).

---

**À quel point dispersées, et dans quelle direction?**  La distance standard et l'ellipse de toutes les bornes :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/bornes.json' | values {g:0, lon, lat, w:1.0} | geo_std_distance 32198 | values {sdd_km:round(sdd / 100) / 10}"
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from '$HOME/bornes.json' | values {g:0, lon, lat, w:1.0} | geo_std_ellipse 32198 | values {major, theta:round(theta), sx_km:round(sigma_x / 100) / 10, sy_km:round(sigma_y / 100) / 10}"
```
```mdtest-output
{sdd_km:6.4}
{major:"y",theta:112.,sx_km:5.8,sy_km:7.}
```

Environ deux tiers des bornes sont à moins de 6,4 km de leur centre.  L'ellipse est plus longue sur son axe `y` (7,0 km
contre 5,8 km), tournée de `theta` ; sa `geometry` peut se tracer telle quelle sur la carte.
