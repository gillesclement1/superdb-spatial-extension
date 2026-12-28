# geo_kde, geo_kde_sum, geo_kde_bandwidth {#geo_kde-geo_kde_sum-geo_kde_bandwidth}

*Opérateurs*

Estime la densité par noyau (quartique) d'un semis de points en un ensemble quelconque de centres, et fournit deux
règles de choix de la largeur de bande

## Synopsis {#synopsis}

```
geo_kde <layer>, <h>
geo_kde_sum <h>
geo_kde_bandwidth <srid>, <method>
```
```
geo_kde            entrée: {cid: any, lon: float64, lat: float64}   (les centres)
                   sortie: {cid, lon, lat, n: int64, density: float64}
geo_kde_sum        entrée: {cid: any, d: float64, w: float64}      (un centre, la distance à un point, son poids)
                   sortie: {cid, n: int64, density: float64}
geo_kde_bandwidth  entrée: {g: any, lon: float64, lat: float64}
                   sortie: {g, n, sigma: float64, h: float64}
```

Bibliothèque : `geo-points.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` et
`geo-stats.spq`) ; [geo_prepare_knn](geo_knn.md) prépare la couche de `geo_kde`. Équivalents R :
`spatstat.explore::density.ppp(X, sigma, kernel = "quartic", edge = FALSE)`, `bw.scott.iso`, `stats::bw.nrd0`.
PostGIS n'offre pas de densité par noyau : `ST_InterpolateRaster` interpole des valeurs, mais n'estime pas une
densité.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `<h>` : mètres ; `density` : points par km² ; `d` de `geo_kde_sum` : mètres ; `sigma` et `h` de `geo_kde_bandwidth` : unité de `<srid>` (le mètre dans une projection) |
| Hypothèse sur les coordonnées | `geo_kde` : longitude et latitude, distances géodésiques sur l'ellipsoïde ; `geo_kde_bandwidth` : dans le plan de `<srid>` |
| Cas limites | centre sans aucun point à moins de `<h>` : densité 0 ; dans `geo_kde_sum`, distance null, négative ou non numérique, ou poids non numérique : ligne d'erreur, écartée du calcul ; `geo_kde_bandwidth` sur moins de 2 points : une erreur |
| Limites | aucune correction des effets de bord : près du bord de la région, la densité est plus faible que si les points se prolongeaient au-delà ; les règles de largeur de bande supposent une distribution unimodale et lisse, et estompent les regroupements de points |
| Lire le résultat | une densité est un comptage lissé : sa carte dépend autant de `<h>` que des points ; choisissez donc une largeur de bande qui révèle la structure des données sans créer d'artefacts |
| Voir aussi | [geo_knn](geo_knn.md) pour préparer la couche, [geo_hex](geo_hex.md) pour les centres, [Semis de points](../statistiques/points.md) |

## Description {#description}

La densité en un centre est la somme du noyau quartique (le noyau *biweight* de Silverman en deux dimensions) sur les
points situés à moins de `<h>` mètres :

```
K(d) = 3 / (π h²) × (1 - d² / h²)²   for d < h, 0 beyond
```

Elle s'exprime en points par km². Chaque point apporte une contribution de volume 1, maximale au point et nulle à la
distance `<h>`. Sur une grille fine de centres, les densités multipliées par la superficie de la cellule totalisent donc
le nombre de points (à l'exception de la part qui excède l'emprise de la grille). Les distances sont géodésiques, sur
l'ellipsoïde. L'opérateur ne corrige pas les effets de bord : près du bord de la région, la densité est plus faible
qu'elle ne le serait si les points se prolongeaient au-delà.

**`geo_kde <layer>, <h>`** renvoie la densité en chaque centre. Il lit les points dans la grille de `geo_knn_points`, en
retenant les cellules qui entourent chaque centre au niveau correspondant à `<h>`. Un centre sans aucun point à moins de
`<h>` reçoit 0. Les centres peuvent être des points quelconques : centres d'[hexagones](geo_hex.md) ou de
[carrés](../functions/st_points.md#geo_square_grid), points du semis eux-mêmes, adresses.

**`geo_kde_sum <h>`** calcule directement la somme, sur des lignes `{cid, d, w}` fournies par l'appelant. Il permet de
calculer une densité pondérée (chaque point compté `w` fois) ou d'utiliser des distances provenant d'une autre source.
Une distance null, négative ou non numérique, ou un poids non numérique, produit une ligne d'erreur, écartée du calcul.
`<h>` doit être un nombre strictement positif.

Le noyau est celui que spatstat appelle `"quartic"`. Le `sigma` de spatstat désigne l'écart type du noyau, et le
noyau quartique d'écart type σ a pour support `h = 2 √2 σ` (`density.ppp(X, sigma = h / (2 * sqrt(2)),
kernel = "quartic")`).

**`geo_kde_bandwidth <srid>, <method>`** calcule une largeur de bande par groupe à partir de la dispersion des points,
dans le plan de `<srid>` (voir [geo_mean_center](geo_centrography.md)). Il renvoie `sigma`, selon la règle de Scott
(`"scott"` : `bw.scott.iso`, la moyenne géométrique des écarts types de x et de y, multipliée par n^-1/6) ou selon celle
de Silverman (`"silverman"` : `bw.nrd0` sur chaque axe, 0,9 min(sd, IQR / 1,34) n^-1/5, puis la moyenne géométrique des
deux). Il renvoie aussi `h = 2 √2 sigma`, le support du noyau quartique de cet écart type. Un groupe de moins de 2
points produit, pour ce groupe, l'erreur `geo_kde_bandwidth: fewer than 2 points`. Ces règles supposent une distribution
unimodale et lisse. Sur des points regroupés, elles produisent un `h` élevé qui estompe les grappes : essayez des
valeurs plus petites, et retenez celle dont la carte révèle la structure des données sans créer d'artefacts.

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

Calculons la largeur de bande des douze lieux selon les deux règles :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'scott' | values {method:'scott', sigma:round(sigma), h:round(h)}" ~/lieux.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'silverman' | values {method:'silverman', sigma:round(sigma), h:round(h)}" ~/lieux.json
```
```mdtest-output
{method:"scott",sigma:3210.,h:9079.}
{method:"silverman",sigma:1649.,h:4665.}
```

---

Préparez les lieux en tant que couche d'une base de données, puis calculez la densité aux centres de carrés de 0,01° qui
couvrent la ville, avec h = 3 km. Conservons les trois carrés les plus denses :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {geometry:{type:'Polygon',coordinates:[[[-71.46,46.73],[-71.17,46.73],[-71.17,46.87],[-71.46,46.87],[-71.46,46.73]]]}} | geo_square_grid 0.01 | values {cid:f'{i} {j}', lon:(i + 0.5) * 0.01, lat:(j + 0.5) * 0.01} | geo_kde 'lieux', 3000.0 | sort -r density | head 3 | values {cid, n, density:round(density * 1000) / 1000}"
```
```mdtest-output
{cid:"-7122 4681",n:5,density:0.373}
{cid:"-7122 4680",n:6,density:0.343}
{cid:"-7123 4681",n:5,density:0.333}
```

Le carré centré sur (-71,215 ; 46,815), près du Parlement et de la gare, compte cinq lieux à moins de 3 km et une
densité de 0,37 par km². Répartis uniformément sur les 485 km² de la ville, les douze lieux donneraient une densité de
0,025. `cid` donne la colonne et la ligne du carré (`i` et `j` de geo_square_grid).

---

Calculons une densité pondérée avec `geo_kde_sum`, à partir des distances d'un centre aux lieux, chaque lieu étant
pondéré selon son poids :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from lieux | values {cid:'parlement', d:geo_geodesic(-71.2141, 46.8087, lon, lat), w:w * 1.0} | geo_kde_sum 3000.0 | values {cid, n, density:round(density * 1000) / 1000}"
```
```mdtest-output
{cid:"parlement",n:6,density:0.76}
```

Les lieux voisins du Parlement ont un poids de 2 ou 3 : la densité pondérée, 0,76 par km², vaut donc environ le double
de la densité non pondérée.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de Montréal en hexagones de 0,25 km² : la densité des commerces est la plus forte, plus de 200 par km², autour de la Plaza Saint-Hubert et sur le Plateau, forte au centre-ville, le long des grandes rues de l'est et dans les centres commerciaux de l'Ouest-de-l'Île](../../images/map-kde-shops.svg)

> Données cartographiques d'OpenStreetMap, © les contributeurs d'OpenStreetMap, disponibles sous la licence Open
> Database License (ODbL) 1.0 — <https://www.openstreetmap.org/copyright>. Extraites le 2026-12-25. Emplacements des commerces
> (`shop=*`) agrégés (regroupés en hexagones de 0,01 km²) pour l'estimation de densité par noyau et le regroupement. Le
> jeu de données dérivé dans `data/osm/` est sous licence ODbL 1.0 (<https://opendatacommons.org/licenses/odbl/1-0/>).<br>
> Fond de carte : données ouvertes de la Ville de Montréal — *Limites administratives de l'agglomération de Montréal
> (arrondissements et villes liées)* et *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0
> (<https://creativecommons.org/licenses/by/4.0/>), consulté le 2026-12-25 ; modifié pour l'affichage ; non approuvé par
> la Ville de Montréal.

Les commerces se concentrent le long des artères commerciales. La zone la plus dense couvre la Plaza Saint-Hubert et le
Plateau, devant le centre-ville ; ailleurs, des îlots de densité signalent les centres commerciaux. Pour délimiter ces
regroupements sous forme de grappes plutôt que de surface continue, voir [geo_dbscan](geo_dbscan.md).

**Construction de la carte.** Les commerces d'OpenStreetMap (`shop=*`, nœuds et chemins) ont été dénombrés par hexagone
de 0,01 km², soit environ 60 m de côté
([data/osm](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/osm), sans nom ni identifiant).
Chaque dénombrement est ensuite reconverti en autant de points placés au centre de son hexagone : le décalage, d'au plus
62 m, demeure faible par rapport à une largeur de bande de 1 km. Les densités sont calculées aux centres des hexagones
de 0,25 km² situés sur la terre ferme. Le script [kde.sh](../../scripts/maps/kde.sh) produit la carte à partir des
données.

Calculons la densité à la Plaza Saint-Hubert avec h = 500 m, à partir des 37 petits hexagones situés à moins de
520 m d'elle (288 commerces). L'extrait contient tous les commerces situés à moins de 500 m : la valeur est donc celle
de l'ensemble des données. L'exemple charge aussi `geo-hex.spq` :

```mdtest-input shops01.json
{"id":1,"c":-3717,"r":1996,"n":1}
{"id":2,"c":-3717,"r":1997,"n":2}
{"id":3,"c":-3716,"r":1992,"n":1}
{"id":4,"c":-3716,"r":1994,"n":9}
{"id":5,"c":-3716,"r":1995,"n":2}
{"id":6,"c":-3716,"r":1997,"n":22}
{"id":7,"c":-3716,"r":1998,"n":20}
{"id":8,"c":-3715,"r":1990,"n":5}
{"id":9,"c":-3715,"r":1991,"n":1}
{"id":10,"c":-3715,"r":1996,"n":4}
{"id":11,"c":-3715,"r":1997,"n":15}
{"id":12,"c":-3714,"r":1993,"n":3}
{"id":13,"c":-3714,"r":1995,"n":24}
{"id":14,"c":-3714,"r":1996,"n":20}
{"id":15,"c":-3714,"r":1999,"n":1}
{"id":16,"c":-3713,"r":1991,"n":1}
{"id":17,"c":-3713,"r":1993,"n":1}
{"id":18,"c":-3713,"r":1995,"n":20}
{"id":19,"c":-3713,"r":1999,"n":9}
{"id":20,"c":-3713,"r":2000,"n":1}
{"id":21,"c":-3712,"r":1993,"n":4}
{"id":22,"c":-3712,"r":1994,"n":24}
{"id":23,"c":-3712,"r":1995,"n":2}
{"id":24,"c":-3712,"r":2000,"n":2}
{"id":25,"c":-3711,"r":1990,"n":2}
{"id":26,"c":-3711,"r":1991,"n":5}
{"id":27,"c":-3711,"r":1993,"n":25}
{"id":28,"c":-3711,"r":1994,"n":9}
{"id":29,"c":-3711,"r":1996,"n":4}
{"id":30,"c":-3711,"r":1997,"n":2}
{"id":31,"c":-3710,"r":1992,"n":14}
{"id":32,"c":-3710,"r":1993,"n":6}
{"id":33,"c":-3710,"r":1998,"n":2}
{"id":34,"c":-3710,"r":1999,"n":1}
{"id":35,"c":-3709,"r":1992,"n":16}
{"id":36,"c":-3709,"r":1994,"n":3}
{"id":37,"c":-3709,"r":1995,"n":5}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby c shops01
super db -attach ~/lake load -q -use shops01 ~/shops01.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-hex.spq -o /dev/null -c "from shops01 | unnest k:=GEO_SEQ[0:n] with id, c, r | values {p:geo_hex_center(c, r, 0.01), tid:id * 1000 + k} | values {layer:'shops', tid, lon:p[0], lat:p[1]} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  values {cid:'Plaza Saint-Hubert', lon:-73.607, lat:45.538}
  | geo_kde 'shops', 500.0 | values {cid, n, density:round(density)}"
```
```mdtest-output
{cid:"Plaza Saint-Hubert",n:278,density:501.}
```

278 commerces se trouvent à moins de 500 m. Avec h = 500 m, la densité atteint 501 par km², contre 290 avec la largeur
de 1 km de la carte : une largeur de bande plus petite produit un maximum plus marqué et plus élevé.

### Dénombrement par hexagones ou densité par noyau ? {#counts-in-hexagons-or-a-kernel-density}

Dénombrés par hexagones de 0,25 km² dans la page de [geo_hex_bin](geo_hex.md#common-uses), les mêmes commerces placent
le centre-ville en tête : 190 commerces dans l'hexagone de la rue Sainte-Catherine, 137 dans celui de la Plaza
Saint-Hubert. La densité par noyau de la carte ci-dessus place au contraire la Plaza Saint-Hubert et le Plateau devant
le centre-ville. Les deux cartes ne se contredisent pas : elles correspondent à deux échelles d'analyse différentes.
- Un hexagone dénombre uniquement les commerces situés à l'intérieur de ses arêtes. Une bande dense qui occupe une
  cellule la place en tête, et un commerce situé de l'autre côté d'une arête est attribué à la cellule voisine. La
  réponse dépend de la taille des cellules et de la position de la grille.
- Un noyau additionne les commerces de tout le voisinage jusqu'à `h`, chacun pondéré selon sa distance. Un secteur
  composé de nombreuses rues commerçantes rapprochées l'emporte alors sur un maximum étroit. La réponse dépend de la
  largeur de bande : à la Plaza Saint-Hubert, 501 par km² avec h = 500 m, 290 avec h = 1 km.

Voyons les mêmes commerces du centre de la ville avec trois largeurs de bande :

![Trois cartes du centre de Montréal, la densité par noyau des mêmes commerces avec h = 250 m, 1 km et 3 km : à 250 m, de nombreuses taches nettes, la plus dense au centre-ville (1 352 commerces par km²) ; à 1 km, des zones plus larges, la plus dense à la Plaza Saint-Hubert (299 par km²) ; à 3 km, une seule bosse lisse entre les deux (113 par km²)](../../images/maps/kde-bandwidths-montreal.svg)

<small>Données cartographiques d'OpenStreetMap, © les contributeurs d'OpenStreetMap, disponibles sous la licence Open Database License (ODbL) 1.0 — https://www.openstreetmap.org/copyright. Extraites le 2026-12-25. Le jeu de données dérivé dans `data/osm/` est sous licence ODbL 1.0 (https://opendatacommons.org/licenses/odbl/1-0/).</small><br>
<small>Limites administratives : données ouvertes de la Ville de Montréal, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié pour l'affichage ; non approuvé par la Ville de Montréal.</small>

Observez comment le lieu le plus dense se déplace avec la largeur de bande : du centre-ville (250 m) à la Plaza
Saint-Hubert (1 km), puis vers un point situé entre les deux (3 km). Le maximum diminue simultanément de 1 352 à 113
commerces par km². Une petite largeur de bande fait ressortir des rues et des pâtés de maisons ; une grande, des
quartiers. Le script [kde-bandwidths.sh](../../scripts/maps/kde-bandwidths.sh) produit la figure à partir des données.

Aucune des deux méthodes ne donne « la » densité. Avant de conclure sur les lieux où l'activité se concentre, calculez
la carte avec deux ou trois tailles de cellules ou largeurs de bande, et ne retenez que les conclusions qui demeurent
valables dans tous les cas.

---

La densité par noyau transforme des points en une surface lisse, par exemple la densité de terrains contaminés, en
terrains par km². Interprétez `density` comme un comptage par km², lissé sur `h` mètres : un `h` plus grand donne une
carte plus lisse et plus plate.

Prenons des points fictifs à Québec, dans une fenêtre de 0,15° sur 0,1° (environ 11 km sur 11 km) : 20 terrains
contaminés, dont 12 regroupés autour de l'ancien secteur industriel de Saint-Roch (près de (-71,225 ; 46,815)), et
20 autres bâtiments répartis au hasard :

```mdtest-input sites.json
{"tid":1,"kind":"site","lon":-71.2271,"lat":46.8122}
{"tid":2,"kind":"site","lon":-71.2232,"lat":46.8116}
{"tid":3,"kind":"site","lon":-71.2246,"lat":46.8139}
{"tid":4,"kind":"site","lon":-71.2303,"lat":46.8151}
{"tid":5,"kind":"site","lon":-71.2306,"lat":46.8145}
{"tid":6,"kind":"site","lon":-71.2302,"lat":46.8117}
{"tid":7,"kind":"site","lon":-71.2259,"lat":46.8176}
{"tid":8,"kind":"site","lon":-71.2295,"lat":46.8128}
{"tid":9,"kind":"site","lon":-71.2235,"lat":46.8186}
{"tid":10,"kind":"site","lon":-71.2241,"lat":46.8142}
{"tid":11,"kind":"site","lon":-71.2193,"lat":46.8114}
{"tid":12,"kind":"site","lon":-71.2207,"lat":46.8133}
{"tid":13,"kind":"site","lon":-71.2784,"lat":46.7718}
{"tid":14,"kind":"site","lon":-71.2537,"lat":46.8416}
{"tid":15,"kind":"site","lon":-71.2729,"lat":46.8182}
{"tid":16,"kind":"site","lon":-71.2042,"lat":46.7972}
{"tid":17,"kind":"site","lon":-71.2178,"lat":46.7663}
{"tid":18,"kind":"site","lon":-71.2911,"lat":46.7806}
{"tid":19,"kind":"site","lon":-71.1979,"lat":46.8028}
{"tid":20,"kind":"site","lon":-71.2529,"lat":46.8186}
{"tid":21,"kind":"building","lon":-71.232,"lat":46.79}
{"tid":22,"kind":"building","lon":-71.1808,"lat":46.8299}
{"tid":23,"kind":"building","lon":-71.2634,"lat":46.8174}
{"tid":24,"kind":"building","lon":-71.2212,"lat":46.8475}
{"tid":25,"kind":"building","lon":-71.1906,"lat":46.7888}
{"tid":26,"kind":"building","lon":-71.153,"lat":46.7718}
{"tid":27,"kind":"building","lon":-71.2373,"lat":46.8357}
{"tid":28,"kind":"building","lon":-71.2772,"lat":46.8089}
{"tid":29,"kind":"building","lon":-71.2941,"lat":46.8268}
{"tid":30,"kind":"building","lon":-71.1853,"lat":46.8173}
{"tid":31,"kind":"building","lon":-71.1687,"lat":46.7914}
{"tid":32,"kind":"building","lon":-71.1957,"lat":46.8194}
{"tid":33,"kind":"building","lon":-71.213,"lat":46.8056}
{"tid":34,"kind":"building","lon":-71.174,"lat":46.8545}
{"tid":35,"kind":"building","lon":-71.2289,"lat":46.8264}
{"tid":36,"kind":"building","lon":-71.2909,"lat":46.8301}
{"tid":37,"kind":"building","lon":-71.2029,"lat":46.8593}
{"tid":38,"kind":"building","lon":-71.1767,"lat":46.7885}
{"tid":39,"kind":"building","lon":-71.2421,"lat":46.8269}
{"tid":40,"kind":"building","lon":-71.2966,"lat":46.8062}
```

Chargez les terrains et préparez-les comme couche `sites` :

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby tid sites
super db -attach ~/lake load -q -use sites ~/sites.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from sites | where kind == 'site' | values {layer:'sites', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -s -c "from sites | where kind == 'site' | count()"
```
```mdtest-output
20
```

---

**Quelle est la densité des terrains dans trois quartiers ?** Calculons-la en un point de chacun, avec
`h` = 1 500 m :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  values {cid:'Saint-Roch', lon:-71.225, lat:46.815}, {cid:'Sillery', lon:-71.25, lat:46.775}, {cid:'Charlesbourg', lon:-71.27, lat:46.855}
  | geo_kde 'sites', 1500.0 | values {cid, n, density:round(density * 100) / 100}"
```
```mdtest-output
{cid:"Charlesbourg",n:0,density:0.}
{cid:"Saint-Roch",n:12,density:4.41}
{cid:"Sillery",n:0,density:0.}
```

Saint-Roch compte de nombreux terrains à moins de 1,5 km ; les autres quartiers, peu ou aucun. Pour une carte, utilisez
comme centres ceux d'[hexagones](geo_hex.md) ou d'une [grille carrée](../functions/st_points.md#geo_square_grid).

---

**Choisir une largeur de bande.** La règle de Scott, calculée à partir de la dispersion des terrains, fournit un point
de départ à comparer avec des valeurs plus petites :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "where kind == 'site' | values {g:0, lon, lat} | geo_kde_bandwidth 32198, 'scott' | values {n, h:round(h)}" ~/sites.json
```
```mdtest-output
{n:20,h:3228.}
```

Avec une grappe dense entourée de points épars, la règle produit un `h` élevé (3,2 km) qui estompe la grappe de
Saint-Roch : des valeurs de 1 000 à 1 500 m conviennent mieux.

---

**Une densité pondérée** autour de Saint-Roch, chaque terrain étant pondéré par sa superficie en hectares (fictive) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "where kind == 'site' | values {cid:'Saint-Roch', d:geo_geodesic(-71.225, 46.815, lon, lat), w:1.0 + tid % 3} | geo_kde_sum 1500.0 | values {cid, n, ha_per_km2:round(density * 100) / 100}" ~/sites.json
```
```mdtest-output
{cid:"Saint-Roch",n:12,ha_per_km2:8.74}
```
