# geo_clark_evans {#geo_clark_evans}

*Opérateur*

Calcule l'indice du plus proche voisin de Clark et Evans, qui indique si des points sont plus rapprochés que dans une
répartition aléatoire

## Synopsis {#synopsis}

```
geo_clark_evans <area>, <perimeter>
```
```
entrée:  {d: float64}     (pour chaque point, la distance en mètres à son plus proche voisin)
sortie:  {n, d_obs, d_exp, r, z, p, r_donnelly, z_donnelly, p_donnelly}     (une ligne)
```

Bibliothèque : `geo-points.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`
et `geo-stats.spq`). Équivalent R :
`spatstat.explore::clarkevans.test(X, correction = "none" | "Donnelly", alternative = "two.sided")` (test asymptotique).
Équivalent PostGIS : aucun.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `d`, `d_obs`, `d_exp`, `<perimeter>` : mètres ; `<area>` : m² ; `r` : sans unité ; `z` : une cote z ; `p` : bilatéral |
| Hypothèse sur les coordonnées | les distances sont prises telles quelles : géodésiques avec [geo_knn_others](geo_knn.md), ou issues de toute autre source ; les distances planaires de spatstat s'en écartent selon l'échelle de la projection |
| Cas limites | des points en double produisent des distances nulles, qui font baisser `r` ; moins de 2 distances, ou une superficie nulle ou négative : une erreur ; une distance null, négative ou non numérique : une ligne d'erreur, écartée du calcul ; `<perimeter>` null : les colonnes de Donnelly valent null |
| Limites | la correction de Donnelly a été ajustée sur des carrés et des rectangles : pour une région allongée ou découpée, elle reste approximative |
| Lire le résultat | `r` sous 1 : points groupés ; près de 1 : aléatoires ; au-dessus de 1 : réguliers (jusqu'à 2,15 pour un réseau hexagonal). La superficie de la zone d'étude influe autant que les points eux-mêmes : les mêmes points paraissent plus groupés dans une région plus grande |
| Voir aussi | [geo_kest](geo_kest.md) pour toutes les distances, [geo_quadrat_test](geo_quadrat_test.md), [Semis de points](../statistiques/points.md) |

## Description {#description}

`d_obs` est la distance moyenne entre chaque point et son plus proche voisin. `d_exp = 1 / (2 sqrt(n / A))` est
l'espérance de cette distance pour n points répartis au hasard (selon un processus de Poisson) dans une région de
`<area>` m². Leur rapport `r` est inférieur à 1 pour des points groupés, proche de 1 pour des points aléatoires et
supérieur à 1 pour des points réguliers (jusqu'à 2,15 pour un réseau hexagonal). Le test calcule
`z = (r - 1) / se`, avec `se = sqrt((4 - π) A / (4π)) / n / d_exp`, et une valeur `p` bilatérale.

Les points proches du bord de la région perdent une partie de leurs voisins, ce qui allonge leurs distances. La
correction de Donnelly (1978) ajoute `(0.0514 + 0.0412 / sqrt(n)) P / n` à `d_exp`, où `P` est le périmètre
`<perimeter>` en mètres. `r_donnelly`, `z_donnelly` et `p_donnelly` valent null quand `<perimeter>` est null.
spatstat n'offre cette correction que pour des rectangles. La formule a d'ailleurs été ajustée sur des carrés et des
rectangles : pour une région allongée ou découpée, elle reste approximative.

Les distances proviennent de [geo_knn_others](geo_knn.md) `<layer>, 1` (distances géodésiques) ou de toute autre source.
spatstat les mesure dans le plan d'une projection. Sur les 3 617 écoles du Québec, dans la conique conforme de Lambert
du Québec, les distances planaires s'écartent des distances géodésiques de -0,7 % à +0,8 % (0,2 % en moyenne) : c'est
l'effet du facteur d'échelle de la projection. Des points en double produisent des distances nulles, qui font baisser
`r`, car ils forment des grappes réduites à un seul lieu. La superficie de la zone d'étude influe autant que les points
eux-mêmes : les mêmes points paraissent plus groupés dans une région plus grande. Moins de 2 distances, ou une
superficie nulle ou négative, produisent une erreur. Une distance null, négative ou non numérique produit une ligne
d'erreur, que le calcul écarte. Le périmètre doit être null ou un nombre positif ou nul.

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

Reprenons les douze lieux de Québec, dans les 485 km² de la ville :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_knn_others 'lieux', 1 | values {d} | geo_clark_evans 485.0e6, null | values {n, d_obs:round(d_obs), d_exp:round(d_exp), r:round(r * 1000) / 1000, z:round(z * 100) / 100, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:12,d_obs:2867.,d_exp:3179.,r:0.902,z:-0.65,p:0.5161}
```

Les lieux sont un peu plus rapprochés que des lieux répartis au hasard (r 0,90). Avec douze points, toutefois, l'écart
reste compatible avec une répartition aléatoire (p 0,52) : le test ne permet pas de distinguer ce semis d'un semis
aléatoire.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte d'un carré de 1 km du Plateau-Mont-Royal avec ses 3 695 arbres publics en points : des alignements d'arbres de rue le long d'une grille de rues en diagonale et un nuage dense dans le parc La Fontaine ; à côté, la courbe de L(r) moins r, juste sous 0 en deçà de 6 m, puis au-dessus de 0 et montant jusqu'à 17 m à 150 m ; R de Clark-Evans 0,92](../../images/maps/trees-plateau-montreal.svg)

<small>Contient des données de la Ville de Montréal, « Arbres publics sur le territoire de la Ville », Données ouvertes de la Ville de Montréal, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Extrait et attributs retirés par les auteurs. Sans approbation de la Ville de Montréal. Consulté le 2026-12-25.</small>

Les 3 695 arbres publics d'un kilomètre carré du Plateau-Mont-Royal sont plus rapprochés que des arbres répartis au
hasard. Avec la correction de Donnelly pour le bord, le R de Clark-Evans vaut 0,92 : 7,6 m en moyenne jusqu'à l'arbre le
plus proche, contre 8,3 m attendus au hasard (p < 0,001). R indique un léger regroupement, sans préciser l'échelle à
laquelle il se produit ; la fonction L de Ripley ([geo_kest](geo_kest.md)) apporte cette information. L(r) − r reste
juste sous 0 en deçà de 6 m, l'espacement des arbres de rue : deux arbres sont rarement plantés plus près l'un de
l'autre. Au-delà, la courbe devient positive et continue de monter jusqu'à 150 m : les arbres bordent les rues et
remplissent le parc La Fontaine, mais laissent vides les îlots entre les rues.

**Construction de la carte.** L'inventaire de la Ville de Montréal contient les arbres des arrondissements inscrits à
son système. Celui du Plateau-Mont-Royal comprend les arbres de rue et de parc (« État de l'inventaire ») ; or un indice
du plus proche voisin exige un inventaire complet, car un inventaire partiel paraîtrait groupé. Nous ne gardons que les
coordonnées des arbres, dans un carré de 1 km² de la conique conforme de Lambert du Québec situé à l'intérieur de
l'arrondissement
([data/montreal/trees-plateau.jsonl](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/montreal)).
Les distances à l'arbre le plus proche proviennent de [geo_knn_others](geo_knn.md). Le carré sert de fenêtre, de 1 km²
de superficie et de 4 km de périmètre, à la fois pour Clark-Evans et pour K ; la courbe tracée est celle de la
correction isotrope de K (`l_iso`). Le script [trees-ce.sh](../../scripts/maps/trees-ce.sh) trace la carte à partir des
données, en SuperSQL seulement (`sh doc/book-spatial/src/scripts/maps/trees-ce.sh data map.svg` à la racine du dépôt) ;
[fetch-stats.sh](../../scripts/maps/fetch-stats.sh) télécharge les sources et reconstruit les données.

Calculons le même indice dans un carré de rues de 300 m de côté, au coin sud-ouest de la carte (x à partir de
-396 900, y à partir de 183 600 dans la conique conforme de Lambert du Québec), de 0,09 km² de superficie et de
1,2 km de périmètre :

```mdtest-command dir=lib
super db init -q ~/lake5
for t in "key geo_knn_points" "key geo_knn_counts" "tid trees"; do super db -attach ~/lake5 create -q -orderby $t; done
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -c "from '../../../../data/montreal/trees-plateau.jsonl'
  | values {tid:f'{lon} {lat}', lon, lat, p:st_transform(st_point(lon, lat), 4326, 32198).coordinates}
  | where p[0] >= -396900.0 and p[0] < -396600.0 and p[1] >= 183600.0 and p[1] < 183900.0 | values {tid, lon, lat}" | super db -attach ~/lake5 load -q -use trees -
super db -attach ~/lake5 -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from trees | values {layer:'trees', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake5 -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  from trees | values {pid:tid, lon, lat} | geo_knn_others 'trees', 1 | values {d} | geo_clark_evans 90000.0, 1200.0
  | values {n, d_obs:round(d_obs * 10) / 10, r_donnelly:round(r_donnelly * 100) / 100, p_donnelly:p_donnelly < 0.001}"
```
```mdtest-output
{n:117,d_obs:9.8,r_donnelly:0.68,p_donnelly:true}
```

Dans ce carré de rues, les 117 arbres sont fortement groupés (R 0,68) : ils forment des alignements, serrés le long
d'une rue et éloignés de ceux de la rue suivante. Dans un carré de 300 m du parc La Fontaine (x à partir de
-396 300, y à partir de 184 100), le même indice donne R 1,06 pour 572 arbres : des arbres plantés, espacés plus
régulièrement que dans une répartition aléatoire.

---

Le rapport de Clark-Evans donne une première réponse à la question « ces points sont-ils groupés ? ». Un `r` sous 1
signale des points plus rapprochés que dans une répartition aléatoire (groupés) ; près de 1, des points aléatoires ;
au-dessus de 1, des points régulièrement espacés. `p` indique si l'écart pourrait être dû au hasard.

Prenons des points fictifs à Québec, dans une fenêtre de 0,15° sur 0,1° (environ 11 km sur 11 km) : 20 terrains
contaminés, dont 12 groupés autour de l'ancien secteur industriel de Saint-Roch (près de -71,225 ; 46,815), et 20
autres bâtiments répartis au hasard :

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

**Les terrains contaminés sont-ils groupés ?** Mesurons la distance de chaque terrain au terrain le plus proche,
puis rapportons-la à la superficie de la fenêtre (environ 127 km²) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "
  from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_knn_others 'sites', 1
  | values {d} | geo_clark_evans 126.9e6, null
  | values {n, d_obs:round(d_obs), d_exp:round(d_exp), r:round(r * 100) / 100, p:round(p * 1e4) / 1e4}"
```
```mdtest-output
{n:20,d_obs:770.,d_exp:1259.,r:0.61,p:0.0009}
```

Les terrains sont environ 1,6 fois plus rapprochés que des terrains répartis au hasard (R = 0,61), et la valeur p,
très faible, confirme ce regroupement.
