# geo_relrisk, geo_relrisk_bw {#geo_relrisk-geo_relrisk_bw}

*Opérateurs*

Le risque relatif des cas parmi les témoins, par lissage à noyau, et le choix de sa largeur de bande

## Synopsis {#synopsis}

```
geo_relrisk <epsg>, <sigma>
geo_relrisk_bw <epsg>, <window>, <method>
```
```
geo_relrisk     entrée: {pid: any, lon: number, lat: number, case: bool}   (un point : un cas, ou un témoin)
                        {cid: any, lon: number, lat: number}               (une cible, facultative)
                sortie: {pid, case, p, rr, p_norm, rr_norm}   (chaque point, d'après les autres)
                        {cid, p, rr, p_norm, rr_norm}         (chaque cible)
geo_relrisk_bw  entrée: {pid, lon, lat, case}
                sortie: {method, sigma, iopt, at_limit, hmin, hmax, n, n_case, cv: [{h, cv}]}   (une ligne)
```

Bibliothèque : `geo-relrisk.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq`, `geo-stats.spq`,
`geo-points.spq` et `geo-pattern.spq`).  Équivalents dans R : `spatstat::relrisk(X, sigma, at = "points")` (avec
`relative` et `normalise`) et `spatstat::bw.relrisk(X, method)`, X étant un semis de points marqué témoin et cas.
Aucun équivalent dans PostGIS.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `<sigma>`, `hmin`, `hmax`, `h` : mètres ; `p`, `p_norm` : probabilités ; `rr`, `rr_norm` : rapports, sans unité |
| Hypothèse sur les coordonnées | points et cibles en longitude et latitude, projetés dans `<epsg>` en mètres ; les degrés et Web Mercator sont refusés.  La fenêtre de `geo_relrisk_bw` : un rectangle dans `<epsg>`, ou un polygone ou un multipolygone en longitude et latitude |
| Cas limites | un lieu où les témoins ne pèsent rien (aucun `rr` fini), ou une cible sans aucun point à moins de 8 `<sigma>` : une erreur pour ce lieu, les autres sont calculés ; moins de 2 points, ou une seule catégorie : une erreur ; dans `geo_relrisk_bw`, un point hors de la fenêtre : une erreur, écarté, et un `cv` qui n'est pas fini : null |
| Limites | plus de 20 000 000 de paires sont refusées (environ 4 400 points) ; `geo_relrisk_bw` essaie 32 largeurs de bande de `hmin` à `hmax` : `at_limit` vrai signifie que la plage est trop étroite |
| Lire le résultat | `rr_norm` vaut 1 là où les cas sont aussi fréquents que partout, plus de 1 là où ils sont plus fréquents |
| Voir aussi | [geo_kde](geo_kde.md), [geo_kest](geo_kest.md), [Semis de points](../statistiques/points.md) |

## Description {#description}

Où les cas sont-ils plus fréquents que les témoins?  Avec D_case et D_control les densités par noyau des deux
catégories de points en un lieu (le noyau gaussien isotrope de spatstat, d'écart type `<sigma>` mètres) :

- `p = D_case / (D_case + D_control)`, la probabilité qu'un point situé là soit un cas (relrisk) ;
- `rr = D_case / D_control`, le risque d'un cas relativement à un témoin (`relative = TRUE`) ;
- `p_norm = p × n / n_case` et `rr_norm = rr × n_control / n_case` (`normalise = TRUE`) : `rr_norm` est le rapport
  des deux densités, chacune de masse totale 1 ; il vaut 1 là où les cas sont aussi fréquents que partout.

En un point, les densités viennent des autres points (validation croisée par exclusion (leave-one-out), comme relrisk
aux points) ; en une cible, de tous les points (le `densityfun` de spatstat pour chaque catégorie).  Les points et les
cibles sont projetés dans `<epsg>` (en mètres, comme pour [geo_kest](geo_kest.md) : les degrés et Web Mercator sont
refusés).  Comme dans spatstat, une somme prend les points à moins de 8 `<sigma>` et, aux points, au moins ceux qui
sont à moins de deux fois la plus grande distance d'un point à son plus proche voisin.  La correction des effets de
bord de relrisk divise les deux densités en un lieu par la même masse du noyau dans la fenêtre : elle s'annule dans `p`
et `rr` ; aucune fenêtre n'est donc nécessaire.

Les sommes sont mises à l'échelle par la pondération du point le plus proche, de sorte qu'elles ne tombent jamais en
dépassement inférieur de capacité : spatstat les calcule telles quelles et, quand le total tombe sous 8 fois l'epsilon
machine (un seuil qui dépend de l'unité des coordonnées), donne à `p` la catégorie du point le plus proche ; ici, `p`
est calculé.  Un lieu où les témoins ne pèsent rien n'a aucun `rr` fini, et une cible sans aucun point à moins de
8 `<sigma>` n'a aucun `p` : un tel lieu est une erreur, les autres sont calculés.  Moins de 2 points, ou une seule
catégorie, c'est une erreur ; `case` doit être true ou false.

**geo_relrisk_bw** choisit `<sigma>` comme bw.relrisk : 32 largeurs de bande de `hmin` à `hmax` (une suite
géométrique) et, pour chacune, un score de validation croisée `cv`, dont le plus petit donne `sigma` (`iopt` son rang,
à partir de 1 ; `at_limit` vrai quand c'est le premier ou le dernier : spatstat avertit alors que la plage est trop
étroite).  `<method>` vaut `"likelihood"` (la valeur par défaut de bw.relrisk : cv = -moyenne de log p_i, p_i étant la
probabilité de la catégorie du point i d'après les autres) ou `"leastsquares"` (cv = moyenne de (y_i - p_i)², y_i
valant 1 pour un cas).  `hmin` = le plus grand de la plus petite distance entre deux points différents (pas au même
endroit, ou pas de la même catégorie) et de 0,15 / sqrt(n_max / aire) / 5 ; `hmax` = le plus petit du quart de la
diagonale de la boîte de la fenêtre et de 0,15 / sqrt(n_min / aire) × 20, au moins 2 `hmin` (n_max et n_min étant
les effectifs des deux catégories).  La fenêtre est un rectangle dans `<epsg>` `{xmin, ymin, xmax, ymax}`, ou un
polygone ou un multipolygone en lon/lat, comme celle de geo_kest ; un point hors de la fenêtre est une erreur, et il
est écarté (comme avec `ppp`).  Un `cv` qui n'est pas fini (une catégorie d'un seul point : log 0) est null ;
l'absence de tout `cv` fini est une erreur.

**Les mêmes nombres que spatstat.**  `validation/geostat/validate3.sh` compare chaque nombre sur trois semis marqués de
spatstat déplacés en conique conforme de Lambert du Québec (amacrine, 294 points ; les chênes noirs et rouges de
Lansing Woods, 481 ; des nids de fourmis, 97, dans un polygone) : p, rr et leurs versions normalisées aux points pour
7 largeurs de bande, en 160 cibles, et les 32 scores de bw.relrisk par les deux méthodes : à 6e-11 près en valeur
relative.  Les écarts viennent de la projection (l'extension et PROJ diffèrent de quelques nanomètres, et l'exposant du
noyau, d² / 2 sigma², les amplifie quand sigma est petit) : avec les mêmes coordonnées, 6e-14.

**Taille.**  Les paires de points (les points fois les points et les cibles) sont toutes formées : plus de
20 000 000 sont refusées (environ 4 400 points).  geo_relrisk_bw les forme une fois ; son temps va aux pondérations et
aux sommes de chaque point pour chacune des 32 largeurs de bande, dans les distances de coupure : à 4 470 points (près
de la limite), 153 s et 3,9 Go.  Les pondérations sont calculées comme
`exp(-((d - d_min) / sigma) ((d + d_min) / sigma) / 2)`, de sorte qu'aucun carré d'une distance ni de sigma ne tombe en
dépassement inférieur de capacité : avec un sigma de 1e-200 mètre, p est la catégorie du point le plus proche.  Mesuré
sur les 1 334 centroïdes municipaux du Québec (cas : une valeur au-dessus d'un seuil), sigma de 20 km :

| Opération | Temps | Mémoire | spatstat |
|---|---|---|---|
| geo_relrisk, aux points | 1,0 s | 296 Mo | 0,01 s |
| geo_relrisk, les points et 1 600 cibles | 3,6 s | 800 Mo | |
| geo_relrisk_bw, vraisemblance | 12,6 s | 385 Mo | 0,18 s |
| geo_relrisk_bw, moindres carrés | 13,2 s | 400 Mo | 0,10 s |

## Exemples {#examples}

---

```mdtest-input cases.json
{"pid": 1, "lon": -71.16313, "lat": 46.86836, "case": false}
{"pid": 2, "lon": -71.11144, "lat": 46.90849, "case": false}
{"pid": 3, "lon": -71.22172, "lat": 46.80195, "case": true}
{"pid": 4, "lon": -71.3413, "lat": 46.81312, "case": false}
{"pid": 5, "lon": -71.06699, "lat": 46.84979, "case": false}
{"pid": 6, "lon": -71.21522, "lat": 46.81771, "case": true}
{"pid": 7, "lon": -71.20928, "lat": 46.76931, "case": true}
{"pid": 8, "lon": -71.18687, "lat": 46.83479, "case": false}
{"pid": 9, "lon": -71.21164, "lat": 46.82046, "case": true}
{"pid": 10, "lon": -71.26616, "lat": 46.90327, "case": false}
{"pid": 11, "lon": -71.12028, "lat": 46.75192, "case": false}
{"pid": 12, "lon": -71.21809, "lat": 46.81582, "case": true}
{"pid": 13, "lon": -71.16476, "lat": 46.74534, "case": false}
{"pid": 14, "lon": -71.34947, "lat": 46.89428, "case": true}
{"pid": 15, "lon": -71.21789, "lat": 46.82539, "case": true}
{"pid": 16, "lon": -71.05527, "lat": 46.89448, "case": false}
{"pid": 17, "lon": -71.26321, "lat": 46.9123, "case": false}
{"pid": 18, "lon": -71.23752, "lat": 46.81706, "case": true}
{"pid": 19, "lon": -71.28857, "lat": 46.9082, "case": false}
{"pid": 20, "lon": -71.14281, "lat": 46.91331, "case": false}
{"pid": 21, "lon": -71.21206, "lat": 46.81583, "case": true}
{"pid": 22, "lon": -71.24164, "lat": 46.75319, "case": false}
{"pid": 23, "lon": -71.30629, "lat": 46.73303, "case": false}
{"pid": 24, "lon": -71.22517, "lat": 46.83031, "case": true}
{"pid": 25, "lon": -71.34899, "lat": 46.85559, "case": false}
{"pid": 26, "lon": -71.24863, "lat": 46.78199, "case": false}
{"pid": 27, "lon": -71.21427, "lat": 46.81168, "case": true}
{"pid": 28, "lon": -71.25526, "lat": 46.81624, "case": true}
{"pid": 29, "lon": -71.1386, "lat": 46.7314, "case": false}
{"pid": 30, "lon": -71.21745, "lat": 46.81973, "case": true}
```

```mdtest-input risk-places.json
{"cid":1,"lon":-71.22,"lat":46.82}
{"cid":2,"lon":-71.1,"lat":46.75}
```

Trente points près de Québec, dont treize cas, la plupart autour d'un même lieu.  La largeur de bande d'abord :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "fork (geo_relrisk_bw 32198, {xmin:-218000.0, ymin:306000.0, xmax:-193000.0, ymax:330000.0}, 'likelihood') (geo_relrisk_bw 32198, {xmin:-218000.0, ymin:306000.0, xmax:-193000.0, ymax:330000.0}, 'leastsquares') | values {method, sigma:round(sigma * 10) / 10, iopt, at_limit, hmin:round(hmin * 10) / 10, hmax:round(hmax * 10) / 10} | sort method" ~/cases.json
```
```mdtest-output
{method:"leastsquares",sigma:2298.8,iopt:20,at_limit:false,hmin:281.3,hmax:8663.9}
{method:"likelihood",sigma:3577.5,iopt:24,at_limit:false,hmin:281.3,hmax:8663.9}
```

spatstat : `bw.relrisk(X)` 3577,5 et `bw.relrisk(X, "leastsquares")` 2298,8, X étant les points en conique conforme de
Lambert du Québec dans le même rectangle, marqués témoin et cas.

---

Le risque aux deux lieux, sigma de 2 km :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "geo_relrisk 32198, 2000.0 | where has(this, 'cid') | values {cid, p:round(p * 1e4) / 1e4, rr:round(rr * 1e4) / 1e4, p_norm:round(p_norm * 1e4) / 1e4, rr_norm:round(rr_norm * 1e4) / 1e4}" ~/cases.json ~/risk-places.json
```
```mdtest-output
{cid:1,p:0.9602,rr:24.1371,p_norm:2.2159,rr_norm:31.5639}
{cid:2,p:0.0001,rr:0.0001,p_norm:0.0002,rr_norm:0.0001}
```

Au premier lieu, 96 % de la densité est faite de cas : leur densité est 32 fois celle des témoins (chacune
normalisée).  spatstat : `densityfun(split(X)$case, 2000, edge = FALSE)`, et de même pour les témoins, aux deux lieux,
donnent ces rapports.

---

Aux points, chacun d'après les autres :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "geo_relrisk 32198, 2000.0 | head 5 | values {pid, case, p:round(p * 1e4) / 1e4}" ~/cases.json
```
```mdtest-output
{pid:1,case:false,p:0.1549}
{pid:2,case:false,p:0.}
{pid:3,case:true,p:0.9334}
{pid:4,case:false,p:0.0788}
{pid:5,case:false,p:0.}
```

spatstat : `relrisk(X, sigma = 2000, at = "points")`, 0,1549, 0, 0,9334, 0,0788, 0.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de l'île de Montréal en hexagones de 1 km², le risque relatif des collisions qui blessent un piéton par rapport aux autres collisions : au-dessus de 1,25 dans Côte-des-Neiges–Notre-Dame-de-Grâce et ses voisins, et dans une poche autour de Saint-Léonard et de Villeray ; sous 0,5 dans les zones industrielles de Saint-Laurent et de Dorval et dans l'est ; la plus grande partie de l'île près de 1](../../images/maps/relrisk-pedestrians-montreal.svg)

<small>Contient des données de la Ville de Montréal, « Collisions routières » (2012–2021), Données ouvertes de la Ville de Montréal, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Agrégé en hexagones par les auteurs. Sans approbation de la Ville de Montréal. Consulté le 2026-12-25.</small><br>
<small>Fond de carte : données ouvertes de la Ville de Montréal — *Limites administratives de l'agglomération de Montréal* et *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), consulté le 2026-12-25 ; modifié pour l'affichage ; sans approbation de la Ville de Montréal.</small>

Des 218 261 collisions localisées par la Ville de Montréal de 2012 à 2021, 10 722 ont blessé un piéton.  Où sont-elles
surreprésentées?  Le risque relatif (`rr_norm`, le rapport des deux densités, chacune de masse totale 1) dépasse 1,25
dans Côte-des-Neiges–Notre-Dame-de-Grâce, à Côte-Saint-Luc, à Hampstead et à Westmount, et dans une poche autour de
Saint-Léonard et de Villeray, des quartiers résidentiels denses.  La carte montre où les collisions avec un piéton sont
surreprésentées, pas pourquoi : les données ne mesurent pas la marche, et `rr_norm` compare les collisions qui blessent
un piéton aux autres collisions, pas au nombre de piétons ni de résidents.  Il est sous 0,5 dans les zones
industrielles de Saint-Laurent et de Dorval et dans l'est, où les collisions surviennent entre véhicules.  Les
collisions sont localisées par un géocodage automatisé, qui peut être imprécis, et le réseau autoroutier n'est pas dans
les données.

**Comment la carte est faite.**  Le dépôt ne contient que des comptes, par hexagone de 0,25 km²
([data/collisions](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/collisions) : `ped`,
les collisions avec un piéton blessé, `other` les autres) ; aucune collision, rue, date ni heure.  geo_relrisk forme
chaque paire de points et en refuse plus de 20 millions : le script tire un échantillon reproductible aux centres des
hexagones, une collision avec piéton sur 9 et une autre collision sur 180 (2 342 points), ce qui laisse `rr_norm`
inchangé en espérance, puisque chaque densité est divisée par son propre total.  Les cibles sont les 494 hexagones de
1 km² dont le centre est sur la terre ferme ; le noyau gaussien a un écart type de 1,2 km (le critère de vraisemblance
de geo_relrisk_bw continue de baisser jusqu'à sa borne supérieure, 3,3 km, ce qui aplatirait la carte).  Un hexagone
qui compte moins de 20 collisions avec piéton à moins de 1,5 km est laissé en blanc : son estimation viendrait des
queues de noyaux éloignés.  Le script [relrisk-pedestrians.sh](../../scripts/maps/relrisk-pedestrians.sh) trace la
carte à partir des données, en SuperSQL seulement
(`sh doc/book-spatial/src/scripts/maps/relrisk-pedestrians.sh data map.svg` à la racine du dépôt) ;
[fetch-stats.sh](../../scripts/maps/fetch-stats.sh) télécharge les sources et reconstruit les données.

Les mêmes étapes sur les 274 hexagones de 0,25 km² entre Saint-Laurent et Côte-des-Neiges (une collision avec piéton
sur 3, une autre collision sur 60), en deux cibles :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -I geo-hex.spq -s -c "
  fork
    ( from '../../../../data/collisions/montreal-hex.jsonl'
      | values {c, r, ped, other, x:geo_hex_center(c, r, 0.25)}
      | where x[0] > -73.74 and x[0] < -73.60 and x[1] > 45.47 and x[1] < 45.53
      | fork ( values {c, r, case:true, m:(ped + 1) / 3} ) ( values {c, r, case:false, m:(other + 30) / 60} )
      | where m > 0 | unnest i:=_st_range(m) with c, r, case
      | values {pid:f'{c}_{r}_{case}_{i}', lon:geo_hex_center(c, r, 0.25)[0], lat:geo_hex_center(c, r, 0.25)[1], case} )
    ( values {cid:'Côte-des-Neiges', lon:-73.625, lat:45.495}, {cid:'Saint-Laurent', lon:-73.70, lat:45.50} )
  | geo_relrisk 32198, 1000.0 | where has(this, 'cid') | values {cid, rr_norm:round(rr_norm * 100.0) / 100.0} | sort cid"
```
```mdtest-output
{cid:"Côte-des-Neiges",rr_norm:1.42}
{cid:"Saint-Laurent",rr_norm:0.72}
```

Dans Côte-des-Neiges, la part des collisions qui blessent un piéton est 1,4 fois celle de l'ensemble du territoire ;
dans le sud industriel de Saint-Laurent, 0,7 fois.

---

Utilisez le risque relatif quand les points d'intérêt (les cas) doivent être comparés à un fond (les témoins) : les
terrains se regroupent là où les bâtiments se regroupent ; la question est donc de savoir où ils sont surreprésentés.
Lisez `p` comme la probabilité qu'un point situé là soit un cas (de 0 à 1), et `rr` comme la densité des cas sur celle
des témoins ; `rr_norm` vaut 1 là où les cas sont aussi fréquents que partout, plus de 1 là où ils sont plus fréquents.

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

**Où les terrains contaminés sont-ils surreprésentés parmi les bâtiments?**  Les terrains sont les cas, les autres bâtiments les témoins ; les trois plus élevés :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "values {pid:tid, lon, lat, case:kind == 'site'} | geo_relrisk 32198, 1500.0 | where case | sort -r p | head 3 | values {pid, p:round(p * 100) / 100, rr:round(rr * 100) / 100}" ~/sites.json
```
```mdtest-output
{pid:13,p:0.9,rr:8.77}
{pid:6,p:0.81,rr:4.16}
{pid:1,p:0.81,rr:4.14}
```

Autour de ces terrains, 8 ou 9 points sur 10 sont des terrains contaminés, alors qu'ils forment la moitié de
l'ensemble des points : les trois sont dans la grappe de Saint-Roch.

---

**Choisir le lissage.**  La largeur de bande qui prédit le mieux quels points sont des cas, par validation croisée de
vraisemblance :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "values {pid:tid, lon, lat, case:kind == 'site'} | geo_relrisk_bw 32198, {type:'Polygon',coordinates:[[[-71.30,46.76],[-71.15,46.76],[-71.15,46.86],[-71.30,46.86],[-71.30,46.76]]]}, 'likelihood' | values {method, sigma:round(sigma), at_limit}" ~/sites.json
```
```mdtest-output
{method:"likelihood",sigma:1293.,at_limit:false}
```

`at_limit` faux : le meilleur `sigma`, 1,3 km, se trouve à l'intérieur de la plage essayée.

---

**Le risque en des lieux choisis** : donnez des lignes cibles `{cid, lon, lat}` avec les points.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -I geo-relrisk.spq -s -c "fork (from '$HOME/sites.json' | values {pid:tid, lon, lat, case:kind == 'site'}) (values {cid:'Saint-Roch', lon:-71.225, lat:46.815}, {cid:'Sillery', lon:-71.25, lat:46.775}) | geo_relrisk 32198, 1500.0 | where has(this, 'cid') | values {cid, rr:round(rr * 100) / 100}"
```
```mdtest-output
{cid:"Sillery",rr:1.95}
{cid:"Saint-Roch",rr:4.19}
```

À Saint-Roch, la densité des terrains est 4,2 fois celle des autres bâtiments.
