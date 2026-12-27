# geo_kest {#geo_kest}

*Opérateur*

Les fonctions K et L de Ripley : les points sont-ils regroupés ou réguliers à chaque distance r, avec ou sans correction des effets de bord

## Synopsis {#synopsis}

```
geo_kest <epsg>, <window>, <rmax>, <nr>
```
```
entrée:  {lon: number, lat: number}
sortie:  {r, n, area, theo, un, border, trans, iso, l_theo, l_un, l_border, l_trans, l_iso}   (une ligne par r)
```

Bibliothèque : `geo-pattern.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`
et `geo-points.spq`).  Équivalents dans R : `spatstat::Kest(X, r, correction = c("none", "border", "translate",
"isotropic"))` et `Lest`.  Aucun équivalent dans PostGIS.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `r`, `l_*` : mètres ; `area`, `theo` et les colonnes K : m² |
| Hypothèse sur les coordonnées | points en longitude et latitude, projetés en `<epsg>`, une projection en mètres (32198, MTM, UTM) ; les degrés (4326, 4269, 4617) et Web Mercator (3857) sont refusés.  La fenêtre : un rectangle en coordonnées projetées, ou un Polygon ou MultiPolygon en longitude et latitude |
| Cas limites | points hors de la fenêtre : des erreurs, écartés ; `border` null quand aucun point n'est à au moins r du bord ; `trans` et `iso` null pour une fenêtre polygonale et pour r égal ou supérieur à la moitié de la diagonale du rectangle |
| Limites | `<rmax>` supérieur à 0, `<nr>` de 1 à 1 000 ; au-delà de 20 000 000 de paires à examiner, la requête est refusée : réduisez `<rmax>` |
| Lire le résultat | K au-dessus de `theo` (L au-dessus de r) : regroupés à cette distance ; au-dessous : réguliers.  La fenêtre donne la densité et cache les voisins au-delà de son bord : la réponse en dépend |
| Voir aussi | [geo_quadrat_test](geo_quadrat_test.md), [geo_clark_evans](geo_clark_evans.md), [Semis de points](../statistiques/points.md) |

## Description {#description}

`K(r)` est le nombre attendu d'autres points à moins de `r` d'un point type, divisé par la densité des points.
Pour des points placés au hasard (un processus de Poisson), `K(r) = π r²`, la colonne `theo` ; au-dessus, les points sont
regroupés à cette distance ; au-dessous, ils sont réguliers.  `L(r) = sqrt(K(r) / π)`, la transformation de Besag, se lit
plus facilement : `L(r) = r` au hasard (`l_theo`), et sa variance dépend peu de r.

Comme dans spatstat, le calcul est planaire : les points sont projetés en `<epsg>` (une projection en mètres : conique
conforme de Lambert du Québec 32198, MTM, UTM, voir [st_transform](../functions/st_transform.md) ; les degrés, 4326, 4269 ou 4617, sont refusés, avec une seule erreur, tout comme Web Mercator, 3857, dont les superficies sont 2,1 fois trop grandes au Québec), et `r` et `area` sont en mètres et
en m².  La fenêtre, la région où des points auraient pu se trouver, est soit un rectangle en coordonnées projetées,
`{xmin, ymin, xmax, ymax}`, soit un `Polygon` ou un `MultiPolygon` en lon/lat, en forme GeoJSON ou typée (comme celle de `st_makeenvelope`), projeté
sommet par sommet (les trous restent des trous).  La fenêtre compte : sa superficie donne la densité, et son bord cache les voisins situés au-delà.
Les points hors de la fenêtre sont rendus comme des erreurs et écartés, comme `ppp()` les écarte.

Les distances sont `r = k × rmax / nr` pour `k = 0 .. nr`.  Pour chaque r (n points, superficie A) :

| Colonne | Estimation | spatstat |
|---|---|---|
| `un` | `A / (n (n - 1)) × Σ_{i≠j} 1(d_ij ≤ r)`, sans correction : trop basse près du bord | `"none"` |
| `border` | seuls les points à au moins r du bord comptent comme centres : `A / n × Σ_i 1(b_i ≥ r) Σ_j 1(d_ij ≤ r) / Σ_i 1(b_i ≥ r)` ; null quand aucun point n'est aussi loin (NaN dans R) | `"border"` |
| `trans` | chaque paire pondérée par `A / ((a - |dx|)(b - |dy|))`, l'inverse de la part du rectangle a × b où la paire pourrait être déplacée, au plus 100 ; rectangle seulement | `"translate"` |
| `iso` | chaque paire pondérée par 2π sur l'angle du cercle centré sur i passant par j qui se trouve dans le rectangle, au plus 100 ; rectangle seulement | `"isotropic"` (Ripley) |

`trans` et `iso` sont null pour une fenêtre polygonale (spatstat les calcule aussi dans ce cas ; l'extension, pas encore), et
pour r égal ou supérieur à la moitié de la diagonale du rectangle, comme dans spatstat.  Les colonnes `l_*` sont le `sqrt(K / π)` de chacune.
La correction `border` vaut pour toute fenêtre ; c'est celle que spatstat prend par défaut pour de nombreux points.

**Les mêmes nombres que spatstat.**  `validation/geostat/validate2.sh` compare chaque nombre sur un rectangle, un polygone
avec un trou et un petit rectangle où r dépasse la moitié de la diagonale : à 1e-11 près en valeur relative.  spatstat a lui-même
deux façons de calculer : pour un rectangle avec des r également espacés, ou pour les seules corrections none et border, il appelle
son code C (`Krect.engine`, `Kborder.engine`) ; pour un polygone avec translate ou isotropic, une voie en R qui range les
distances par classes.  Les deux divergent sur deux points, et l'extension suit le code C : des points au même endroit
comptent à r = 0 (la voie R donne 0), et la correction `border` utilise la distance exacte au bord (la voie R, sa
classe, ici jusqu'à 2 % d'écart).

**Limites.**  `rmax` est un nombre supérieur à 0, `nr` un entier de 1 à 1 000.  Les paires à moins de `rmax` sont trouvées sur une
grille de cellules de côté `rmax` ; au-delà de 20 000 000 de paires à examiner, la requête est refusée d'emblée : réduisez `rmax`.  Les 3 617
écoles publiques du Québec dans un rectangle, `rmax` de 20 km, `nr` de 100 : 0,4 s ; les 484 écoles de Montréal dans son
polygone (371 sommets), `rmax` de 3 km : 0,15 s.

## Exemples {#examples}

---

```mdtest-input points.json
{"lon":-71.2094274,"lat":46.8003827}
{"lon":-71.1885423,"lat":46.8020984}
{"lon":-71.2021957,"lat":46.8013916}
{"lon":-71.2118421,"lat":46.7988534}
{"lon":-71.1879688,"lat":46.7971174}
{"lon":-71.2019008,"lat":46.7958264}
{"lon":-71.1986056,"lat":46.8015077}
{"lon":-71.2025315,"lat":46.799964}
{"lon":-71.2065758,"lat":46.8040785}
{"lon":-71.2093654,"lat":46.8023444}
{"lon":-71.2112455,"lat":46.8033874}
{"lon":-71.2086939,"lat":46.7985301}
{"lon":-71.194778,"lat":46.7981811}
{"lon":-71.1920175,"lat":46.7978341}
{"lon":-71.2027649,"lat":46.7987676}
{"lon":-71.2108325,"lat":46.8020537}
{"lon":-71.1978796,"lat":46.7960177}
{"lon":-71.2111656,"lat":46.7961622}
{"lon":-71.1949046,"lat":46.7967481}
{"lon":-71.1956864,"lat":46.7975965}
{"lon":-71.2033165,"lat":46.7955737}
{"lon":-71.2129193,"lat":46.8027707}
{"lon":-71.1876786,"lat":46.796878}
{"lon":-71.1928368,"lat":46.7965707}
{"lon":-71.204078,"lat":46.798352}
{"lon":-71.1995504,"lat":46.7974598}
{"lon":-71.1976468,"lat":46.7971829}
{"lon":-71.1921214,"lat":46.7972193}
{"lon":-71.1998359,"lat":46.8022636}
{"lon":-71.1921978,"lat":46.8044889}
{"lon":-71.1999013,"lat":46.8020772}
{"lon":-71.1941554,"lat":46.797695}
{"lon":-71.2099792,"lat":46.8039367}
{"lon":-71.2087664,"lat":46.8038971}
{"lon":-71.2125416,"lat":46.8015063}
{"lon":-71.1978241,"lat":46.8042468}
{"lon":-71.1917835,"lat":46.7972696}
{"lon":-71.2127344,"lat":46.7962372}
{"lon":-71.2092124,"lat":46.8022864}
{"lon":-71.1951965,"lat":46.7977334}
```

Quarante points dans un rectangle de 2 km × 1 km en conique conforme de Lambert du Québec (EPSG:32198), près de Québec :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_kest 32198, {xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}, 1500.0, 15 | where r in [300.0, 500.0, 1000.0, 1200.0] | values {r, theo:round(theo), un:round(un), border:round(border), trans:round(trans), iso:round(iso)}" ~/points.json
```
```mdtest-output
{r:300.,theo:282743.,un:269231.,border:158333.,trans:323672.,iso:351339.}
{r:500.,theo:785398.,un:479487.,border:null,trans:650163.,iso:719427.}
{r:1000.,theo:3141593.,un:1312821.,border:null,trans:3103622.,iso:2985280.}
{r:1200.,theo:4523893.,un:1528205.,border:null,trans:null,iso:null}
```

spatstat donne la même chose : `Kest(X, r = (0:15) * 1500 / 15)` à r = 300 m, `un` 269 231, `border` 158 333, `trans`
323 672, `iso` 351 339.  Les points sont aléatoires, uniformes dans le rectangle : les estimations corrigées restent près de `theo`,
tandis que `un`, sans correction, tombe de plus en plus sous elle à mesure que r augmente (à 1 000 m, 1,3 million contre 3,1), parce que
le bord cache de plus en plus de voisins.  À 1 200 m, au-delà de la moitié de la diagonale (1 118 m), les estimations corrigées sont
null ; dès 500 m, aucun point n'est aussi loin du bord, donc `border` est null aussi.

---

L, la même chose en mètres : `l_iso` près de `r` signifie aucun regroupement à cette distance.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -f line -c "values {lon, lat} | geo_kest 32198, {xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}, 1000.0, 4 | values f'r {r}: L iso {round(l_iso)}, L un {round(l_un)}'" ~/points.json
```
```mdtest-output
r 0: L iso 0, L un 0
r 250: L iso 276, L un 251
r 500: L iso 479, L un 391
r 750: L iso 730, L un 541
r 1000: L iso 975, L un 646
```

---

La fenêtre peut être un polygone en lon/lat ; les points hors de celle-ci sont écartés, chacun rendu comme une erreur :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.215,46.796],[-71.2,46.796],[-71.2,46.805],[-71.215,46.805],[-71.215,46.796]]]}, 200.0, 1 | where not is_error(this) | values {r, n, area:round(area), un:round(un), border:round(border), iso}" ~/points.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.215,46.796],[-71.2,46.796],[-71.2,46.805],[-71.215,46.805],[-71.215,46.796]]]}, 200.0, 1 | where is_error(this) | count()" ~/points.json
```
```mdtest-output
{r:0.,n:18,area:1142121.,un:0.,border:0.,iso:null}
{r:200.,n:18,area:1142121.,un:164227.,border:142765.,iso:null}
22
```

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**Une carte commentée.**  Les arbres publics d'un kilomètre carré du Plateau-Mont-Royal, avec leur L(r) − r jusqu'à 150
m à côté, se trouvent sur la page de [geo_clark_evans](geo_clark_evans.md#common-uses) : les arbres sont un peu plus proches
que des arbres placés au hasard sous 6 m, et de plus en plus regroupés au-dessus.

Utilisez le K de Ripley (ou sa forme L) pour voir à quelles distances les points se regroupent : Clark-Evans ne regarde que le plus proche
voisin, K chaque distance jusqu'à `rmax`.  Lisez `l_border` par rapport à `l_theo` (= r) : au-dessus, plus de voisins
à moins de r qu'au hasard (regroupement à cette échelle) ; au-dessous, moins (espacement régulier).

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

---

**À quelles distances les terrains contaminés se regroupent-ils?**  L tous les 500 m jusqu'à 2 km, avec la correction `border` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "where kind == 'site' | values {lon, lat} | geo_kest 32198, {type:'Polygon',coordinates:[[[-71.30,46.76],[-71.15,46.76],[-71.15,46.86],[-71.30,46.86],[-71.30,46.76]]]}, 2000.0, 4 | where r > 0.0 | values {r, l_theo, l_border:round(l_border)}" ~/sites.json
```
```mdtest-output
{r:500.,l_theo:500.,l_border:2733.}
{r:1000.,l_theo:1000.,l_border:3877.}
{r:1500.,l_theo:1500.,l_border:3990.}
{r:2000.,l_theo:2000.,l_border:4193.}
```

L est bien au-dessus de r à chaque distance : les terrains ont environ trois fois plus de voisins à moins de 1 km que des terrains placés au hasard.  Pour une fenêtre polygonale, `trans` et `iso` sont null ; un rectangle en coordonnées projetées donne les quatre corrections.
