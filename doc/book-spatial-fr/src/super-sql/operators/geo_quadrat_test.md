# geo_quadrat_test {#geo_quadrat_test}

*Opérateur*

Applique le test des quadrats : découpe la fenêtre d'étude en une grille, dénombre les points de chaque cellule et compare
ces effectifs à ceux d'une répartition uniforme

## Synopsis {#synopsis}

```
geo_quadrat_test <epsg>, <window>, <nx>, <ny>
```
```
entrée:  {lon: number, lat: number}
sortie:  {n, nx, ny, tiles, X2, df, p, p_clustered, p_regular,
          quadrats: [{i, j, observed, expected, area, residual}]}                 (une ligne)
```

Bibliothèque : `geo-pattern.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`,
`st-extra.spq`, `geo-stats.spq` et `geo-points.spq`). Équivalent R : `spatstat::quadrat.test(X, nx, ny)` (méthode
`"Chisq"`). PostGIS n'a pas d'équivalent.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `observed`, `expected` : nombres de points ; `area` : m² ; `X2`, `residual` : sans unité ; `df` : degrés de liberté ; `p` : bilatérale, `p_clustered` et `p_regular` : unilatérales |
| Hypothèse sur les coordonnées | comme pour [geo_kest](geo_kest.md) : points en longitude et en latitude, projetés en mètres dans `<epsg>` ; les codes en degrés (4326, 4269, 4617) et Web Mercator (3857) sont refusés |
| Cas limites | points hors de la fenêtre : erreurs, écartés ; quadrats qui ne rencontrent pas la fenêtre : écartés ; moins de 2 quadrats qui la rencontrent : erreur |
| Limites | `<nx>` et `<ny>` entiers à partir de 1, au plus 10 000 quadrats ; l'approximation par la loi du khi-deux exige des effectifs attendus d'environ 5 ou plus : sinon, choisissez moins de quadrats |
| Lire le résultat | `p_clustered` faible : les effectifs des quadrats varient davantage que sous une répartition aléatoire, les points forment des grappes ; `p_regular` faible : la répartition est plus régulière que sous une répartition aléatoire |
| Voir aussi | [geo_kest](geo_kest.md), [La loi du khi-deux](../functions/geo_norm.md#the-chi-squared-distribution), [Semis de points](../statistiques/points.md) |

## Description {#description}

L'opérateur découpe le rectangle englobant de la fenêtre (le `Frame(W)` de spatstat) en `nx` colonnes et `ny` lignes
de même taille. Il découpe ensuite chaque quadrat selon le contour de la fenêtre et écarte ceux qui ne la rencontrent
pas. Sous
l'hypothèse d'une répartition uniforme et aléatoire (le hasard spatial complet), un quadrat contiendrait en moyenne
`expected = n × area / A` points, où A désigne l'aire de la fenêtre. La statistique de Pearson
`X2 = Σ (observed - expected)² / expected` suit une loi du khi-deux à `df = quadrats - 1` degrés de liberté
([geo_chisq_sf](../functions/geo_norm.md#the-chi-squared-distribution)). Trois valeurs p en découlent :
- `p`, bilatérale : deux fois la plus petite queue, comme le fait R par défaut ;
- `p_clustered`, la queue supérieure : les effectifs varient davantage que sous une répartition aléatoire, ce qui
  indique des grappes ;
- `p_regular`, la queue inférieure : la répartition est plus régulière que sous une répartition aléatoire.

`residual` est le résidu de Pearson, `(observed - expected) / sqrt(expected)`. `i` numérote les colonnes à partir de
l'ouest et `j`, les lignes à partir du sud (spatstat numérote ses lignes à partir du nord).

La projection, la fenêtre et les points hors de la fenêtre se traitent comme dans [geo_kest](geo_kest.md) : un code EPSG
en degrés (4326, 4269, 4617) ou Web Mercator (3857, 900913) est refusé et produit une seule erreur. L'approximation par
la loi du khi-deux exige des effectifs attendus d'environ 5 ou plus (spatstat émet un avertissement en deçà) ; sinon,
choisissez moins de quadrats.

**Concordance avec spatstat.** Sur un rectangle, chaque nombre concorde à 1e-11 près en valeur relative. Sur un
polygone, spatstat découpe les quadrats avec polyclip, qui arrondit les coordonnées à des entiers de sa propre échelle :
ses aires s'écartent alors jusqu'à 5e-9, et son X2 aussi. L'extension effectue au contraire un découpage exact
(algorithme de Sutherland et Hodgman). Ses aires concordent avec celles de GEOS à 1e-13 près, et son X2 concorde à 1e-12
près avec le test calculé dans R à partir de ces aires, et à 2e-7 près avec celui de spatstat lui-même.

**Limites.** `nx` et `ny` sont des entiers à partir de 1, pour au plus 10 000 quadrats ; si moins de 2 quadrats
rencontrent la fenêtre, l'opérateur renvoie une erreur. Quant au temps de calcul, le test des 484 écoles de
Montréal dans le polygone de la ville (371 sommets), en 10 × 10, prend 0,2 s ; celui des 3 617 écoles du Québec dans
un rectangle, en 50 × 50, prend 0,1 s.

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

Reprenons les quarante points aléatoires de [geo_kest](geo_kest.md), dans leur rectangle de 2 km × 1 km découpé en
4 × 2 quadrats :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_quadrat_test 32198, {xmin:-206749.0, ymin:314995.0, xmax:-204749.0, ymax:315995.0}, 4, 2 | values {n, tiles, X2, df, p:round(p * 1e4) / 1e4, counts:[unnest quadrats | values observed]}" ~/points.json
```
```mdtest-output
{n:40,tiles:8,X2:8.4,df:7,p:0.5973,counts:[4,9,4,3,8,4,6,2]}
```

L'effectif attendu de chaque quadrat est de cinq points. Les effectifs observés varient dans les limites d'une
répartition aléatoire, et p reste éloignée de 0.

---

Plaçons maintenant les mêmes points dans un polygone en longitude et en latitude, dont le rectangle englobant est
découpé en 2 × 2. L'opérateur écarte les points hors du polygone :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "values {lon, lat} | geo_quadrat_test 32198, {type:'Polygon',coordinates:[[[-71.215,46.796],[-71.19,46.796],[-71.19,46.805],[-71.215,46.805],[-71.215,46.796]]]}, 2, 2 | where not is_error(this) | unnest quadrats | values {i, j, observed, expected:round(expected * 100) / 100, area:round(area)}" ~/points.json
```
```mdtest-output
{i:0,j:0,observed:7,expected:8.52,area:463423.}
{i:0,j:1,observed:10,expected:8.98,area:488258.}
{i:1,j:0,observed:12,expected:8.98,area:488382.}
{i:1,j:1,observed:6,expected:8.52,area:463473.}
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

Employez le test des quadrats pour déterminer si des points se répartissent uniformément sur un territoire. Le test
dénombre les points dans une grille de tuiles et compare chaque effectif à l'effectif attendu sous une répartition
aléatoire. Une faible valeur de `p_clustered` signifie que certaines tuiles contiennent nettement plus de points que
la proportion attendue.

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

**Les terrains contaminés se répartissent-ils uniformément sur la ville ?** Découpons la fenêtre en 3 × 2 tuiles :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "where kind == 'site' | values {lon, lat} | geo_quadrat_test 32198, {type:'Polygon',coordinates:[[[-71.30,46.76],[-71.15,46.76],[-71.15,46.86],[-71.30,46.86],[-71.30,46.76]]]}, 3, 2 | values {n, X2:round(X2 * 10) / 10, df, p_clustered:round(p_clustered * 1e4) / 1e4, counts:[unnest quadrats | values observed]}" ~/sites.json
```
```mdtest-output
{n:20,X2:27.1,df:5,p_clustered:0.0001,counts:[2,3,2,12,1,0]}
```

Une tuile contient 12 des 20 terrains, alors que l'effectif attendu est de 3,3 : les terrains ne se répartissent pas
uniformément.

---

**Quelles tuiles contiennent plus de points que prévu ?** Les résidus sont positifs là où l'effectif observé dépasse
l'effectif attendu :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -I geo-pattern.spq -s -c "where kind == 'site' | values {lon, lat} | geo_quadrat_test 32198, {type:'Polygon',coordinates:[[[-71.30,46.76],[-71.15,46.76],[-71.15,46.86],[-71.30,46.86],[-71.30,46.76]]]}, 3, 2 | unnest quadrats | where residual > 1.0 | values {i, j, observed, residual:round(residual * 100) / 100}" ~/sites.json
```
```mdtest-output
{i:1,j:1,observed:12,residual:4.59}
```
