# geo_gi, geo_gi_star {#geo_gi-geo_gi_star}

*Opérateurs*

Calculent le G local de Getis et Ord, qui révèle les points chauds et les points froids

## Synopsis {#synopsis}

```
geo_gi <wid>
geo_gi_star <wid>
```
```
entrée:  {id: any, v: number}
sortie:  {id, v, g, e_g, var_g, z, p}     (une ligne par id)
```

Bibliothèque : `geo-stats.spq` (avec `geo-types.spq`, `geo.spq` et `geo-knn.spq`). Équivalent R :
`spdep::localG(x, listw, zero.policy = TRUE)`, dont l'attribut `internals` donne `g`, `e_g` et `var_g` ;
`geo_gi_star` équivaut à `localG` appliquée à `include.self(nb)`. Équivalent PostGIS : aucun.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `g` : une part du total des valeurs, sans unité ; `z` : une cote z ; `p` : valeur p bilatérale |
| Cas limites | `z` et `p` valent null quand la variance est nulle : une île pour `geo_gi` ; pour `geo_gi_star`, une unité qui a toutes les unités pour voisines ; des valeurs toutes égales ; une valeur null ou NaN : écartée et renvoyée sous forme d'erreur, mais encore comptée dans les sommes de ligne de ses voisins |
| Limites | les valeurs doivent être des comptes ou des montants positifs, car G représente une part de leur total |
| Lire le résultat | un `z` positif signale un point chaud (des valeurs élevées autour de l'unité) ; un `z` négatif, un point froid |
| Voir aussi | [geo_weights_self](geo_weights.md) pour `geo_gi_star` sur des pondérations standardisées, [geo_emerging_hotspots](geo_emerging_hotspots.md), [Points chauds et taux](../statistiques/hotspots.md) |

## Description {#description}

Gi compare la somme des valeurs autour d'une unité à celle que recueilleraient les mêmes pondérations si les valeurs
étaient réparties au hasard. `geo_gi` exclut l'unité elle-même : il ignore les paires `(i, i)` des pondérations.
`geo_gi_star` l'inclut, avec la pondération de la paire `(i, i)` quand la matrice en contient une, et 1 sinon. Avec des
pondérations binaires (`nb2listw(include.self(nb), style = "B")` de spdep), aucune paire n'est donc à ajouter. Pour des
pondérations standardisées qui incluent l'unité, chargez les paires `(i, i)` avec [geo_weights_self](geo_weights.md)
avant `geo_weights_row`.

```
G*i: x̄, s² sur toutes les valeurs          EG = W_i x̄     VG = s² (n S1_i - W_i²) / (n - 1)
Gi:  x̄_i, s_i² sur les autres valeurs       EG = W_i x̄_i   VG = s_i² ((n - 1) S1_i - W_i²) / (n - 2)
z = (Σ_j w_ij x_j - EG) / sqrt(VG)
```

où `W_i` et `S1_i` sont respectivement la somme des pondérations de l'unité et la somme de leurs carrés, et où s²
a pour diviseur n. `g` est le décalage divisé par la somme des valeurs (sans `x_i` pour Gi) ; `e_g` et `var_g` sont
son espérance et sa variance ; `p` est bilatérale. Un z positif signale un point chaud (des valeurs élevées autour de
l'unité) ; un z négatif, un point froid. `z` et `p` valent null quand la variance est nulle : une île pour Gi ; pour
G*i, une unité qui a toutes les unités pour voisines ; ou des valeurs toutes égales. Les valeurs doivent être des
comptes ou des montants positifs, car G représente une part de leur total.

L'opérateur calcule les moyennes, les variances et `lag - EG` à partir des écarts des valeurs à la plus petite
d'entre elles, et non à partir de Σx² - n x̄². Des valeurs comme 1e9 + 3, 1e9 + 1, … conservent ainsi toute leur
précision. Sur ces valeurs, localG de spdep donne NaN et Inf pour certaines unités, mais retrouve la cote z de
l'extension une fois 1e9 soustrait.

**Unités sans valeur.** Écartez-les avant de standardiser les pondérations. `moran.test(…, na.action = na.omit)` et
les autres fonctions de spdep standardisent de nouveau les lignes sur les unités conservées, alors que cette
bibliothèque emploie les pondérations telles qu'elles sont enregistrées. Filtrez donc les unités
(`where v is not null`), construisez la matrice sur ces unités ou restreignez-la à elles, puis appliquez
`geo_weights_row`. Une valeur null ou NaN transmise à la statistique est écartée et renvoyée sous forme de ligne
d'erreur, mais les pondérations de ses voisins la comptent encore dans leurs sommes de ligne.

## Exemples {#examples}

---

```mdtest-input quartiers.json
{"id":1,"v":2.0,"events":2,"pop":400,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.8],[-71.24,46.8],[-71.24,46.81],[-71.25,46.81],[-71.25,46.8]]]}}
{"id":2,"v":3.0,"events":0,"pop":150,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.8],[-71.23,46.8],[-71.23,46.81],[-71.24,46.81],[-71.24,46.8]]]}}
{"id":3,"v":4.0,"events":5,"pop":900,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.8],[-71.22,46.8],[-71.22,46.81],[-71.23,46.81],[-71.23,46.8]]]}}
{"id":4,"v":3.0,"events":1,"pop":300,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.81],[-71.24,46.81],[-71.24,46.82],[-71.25,46.82],[-71.25,46.81]]]}}
{"id":5,"v":5.0,"events":8,"pop":1200,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.81],[-71.23,46.81],[-71.23,46.82],[-71.24,46.82],[-71.24,46.81]]]}}
{"id":6,"v":8.0,"events":3,"pop":250,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.81],[-71.22,46.81],[-71.22,46.82],[-71.23,46.82],[-71.23,46.81]]]}}
{"id":7,"v":4.0,"events":0,"pop":80,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.82],[-71.24,46.82],[-71.24,46.83],[-71.25,46.83],[-71.25,46.82]]]}}
{"id":8,"v":8.0,"events":6,"pop":700,"geometry":{"type":"Polygon","coordinates":[[[-71.24,46.82],[-71.23,46.82],[-71.23,46.83],[-71.24,46.83],[-71.24,46.82]]]}}
{"id":9,"v":12.0,"events":12,"pop":1500,"geometry":{"type":"Polygon","coordinates":[[[-71.23,46.82],[-71.22,46.82],[-71.22,46.83],[-71.23,46.83],[-71.23,46.82]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "wid geo_weights" "id quartiers"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use quartiers ~/quartiers.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from quartiers | values {id, geometry} | geo_weights_contig 'reine', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'reine' | geo_weights_row | values {...this, wid:'reine_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | count() by wid | sort wid"
```
```mdtest-output
{wid:"reine",count:40}
{wid:"reine_w",count:40}
```

---

Calculons Gi* avec les pondérations binaires, puis Gi avec les pondérations standardisées :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_gi_star 'reine' | where id in [1, 9] | values {id, g:round(g * 1e4) / 1e4, z:round(z * 1e3) / 1e3, p:round(p * 1e4) / 1e4}"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "from quartiers | values {id, v} | geo_gi 'reine_w' | where id in [1, 9] | values {id, z:round(z * 1e3) / 1e3}"
```
```mdtest-output
{id:1,g:0.2653,z:-1.815,p:0.0696}
{id:9,g:0.6735,z:2.32,p:0.0203}
{id:1,z:-1.521}
{id:9,z:2.298}
```

Le quartier 9 et ses voisins portent les valeurs élevées et forment un point chaud ; le quartier 1 forme un point froid.

## Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

![Carte de Montréal en hexagones de 1 km² : une bande de points chauds de terrains contaminés à 99 % va du Sud-Ouest au centre-ville jusqu'à Rosemont et Hochelaga, avec quelques points chauds plus petits ailleurs ; des points froids à 90 à 95 % couvrent l'Ouest-de-l'Île](../../images/map-gi-contaminated-sites.svg)

> Données : *Répertoire des terrains contaminés (GTC)*, ministère de l'Environnement, de la Lutte contre les changements
> climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (gouvernement du Québec), par Données Québec,
> sous licence CC BY 4.0 (<https://creativecommons.org/licenses/by/4.0/>). Consulté le 2026-12-25. Modifications : les
> positions des terrains sont regroupées en hexagones de 1 km ; la statistique Gi* de Getis-Ord est calculée. Le répertoire
> compile les cas portés à l'attention du ministère et n'est pas un inventaire exhaustif. Le gouvernement du Québec
> n'approuve pas cette carte.<br>
> Fond de carte : données ouvertes de la Ville de Montréal — *Limites administratives de l'agglomération de Montréal
> (arrondissements et villes liées)* et *Limites terrestres de l'île de Montréal (archives)*, CC BY 4.0
> (<https://creativecommons.org/licenses/by/4.0/>), consulté le 2026-12-25 ; modifié pour l'affichage ; la Ville de
> Montréal n'approuve pas cette carte.

Les terrains contaminés se concentrent dans une bande d'anciens quartiers industriels, qui s'étend du Sud-Ouest et
du canal de Lachine au centre-ville, puis jusqu'à Rosemont et Hochelaga. L'Ouest-de-l'Île, surtout résidentiel, forme
un point froid.

**Construction de la carte.** Nous ne lisons que les coordonnées du répertoire, que nous regroupons en hexagones
de 1 km² avec [geo_hex_cell](geo_hex.md) ; les comptes se trouvent dans
[data/gtc](https://github.com/gillesclement1/superdb-spatial-extension/tree/main/data/gtc) du dépôt. Nous gardons
les hexagones dont le centre se trouve sur la terre ferme ([geo_scan](geo_scan.md) du territoire terrestre de
Montréal sur la grille de geo_hex), avec 0 là où ne se trouve aucun terrain. Les pondérations relient chaque hexagone à
ses six voisins ([geo_weights_contig](geo_weights.md)), et Gi* inclut l'hexagone lui-même. Le script
[gi.sh](../../scripts/maps/gi.sh) dessine la carte à partir des données, en SuperSQL seulement : `st_assvg` convertit
les géométries en SVG ([fetch.sh](../../scripts/maps/fetch.sh) télécharge les sources et reconstruit les données).

Appliquons les mêmes étapes à 30 hexagones de la carte, autour de son point chaud le plus fort. `id` numérote les
hexagones, `c` et `r` donnent la colonne et la rangée de geo_hex_cell, et `n`, le nombre de terrains. L'exemple lit
aussi `geo-rel.spq`, `st.spq`, `st-extra.spq` et `geo-hex.spq` :

```mdtest-input hexmtl.json
{"id":1,"c":-373,"r":191,"n":7}
{"id":2,"c":-373,"r":192,"n":6}
{"id":3,"c":-373,"r":193,"n":4}
{"id":4,"c":-373,"r":194,"n":1}
{"id":5,"c":-373,"r":195,"n":8}
{"id":6,"c":-372,"r":191,"n":5}
{"id":7,"c":-372,"r":192,"n":2}
{"id":8,"c":-372,"r":193,"n":1}
{"id":9,"c":-372,"r":194,"n":2}
{"id":10,"c":-372,"r":195,"n":0}
{"id":11,"c":-371,"r":191,"n":21}
{"id":12,"c":-371,"r":192,"n":8}
{"id":13,"c":-371,"r":193,"n":7}
{"id":14,"c":-371,"r":194,"n":0}
{"id":15,"c":-371,"r":195,"n":1}
{"id":16,"c":-370,"r":191,"n":5}
{"id":17,"c":-370,"r":192,"n":21}
{"id":18,"c":-370,"r":193,"n":12}
{"id":19,"c":-370,"r":194,"n":7}
{"id":20,"c":-370,"r":195,"n":11}
{"id":21,"c":-369,"r":191,"n":10}
{"id":22,"c":-369,"r":192,"n":24}
{"id":23,"c":-369,"r":193,"n":26}
{"id":24,"c":-369,"r":194,"n":23}
{"id":25,"c":-369,"r":195,"n":11}
{"id":26,"c":-368,"r":192,"n":12}
{"id":27,"c":-368,"r":193,"n":5}
{"id":28,"c":-368,"r":194,"n":34}
{"id":29,"c":-367,"r":192,"n":3}
{"id":30,"c":-367,"r":194,"n":0}
```

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby c hexmtl
super db -attach ~/lake load -q -use hexmtl ~/hexmtl.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hex.spq -o /dev/null -c "from hexmtl | values {id, geometry:geo_hex_polygon(c, r, 1.0)} | geo_weights_contig 'hexmtl', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from hexmtl | values {id, v:n} | geo_gi_star 'hexmtl'
  | values {id, v, z:round(z * 100) / 100, spot:z >= 1.96 ? 'hot' : z <= -1.96 ? 'cold' : 'none'}
  | where spot != 'none' | sort -r z"
```
```mdtest-output
{id:23,v:26.,z:3.45,spot:"hot"}
{id:24,v:23.,z:2.87,spot:"hot"}
{id:18,v:12.,z:2.68,spot:"hot"}
{id:25,v:11.,z:2.53,spot:"hot"}
{id:28,v:34.,z:2.23,spot:"hot"}
{id:22,v:24.,z:2.19,spot:"hot"}
{id:8,v:1.,z:-1.96,spot:"cold"}
{id:3,v:4.,z:-2.01,spot:"cold"}
{id:14,v:0.,z:-2.25,spot:"cold"}
{id:9,v:2.,z:-2.35,spot:"cold"}
```

Sur 30 hexagones, Gi* compare chacun à la moyenne de ces 30 seulement. Les hexagones du point chaud ressortent, et
ceux de sa bordure ouest, froids ici, se situent dans la moyenne à l'échelle de l'île entière.

---

Gi* sert à cartographier les points chauds et les points froids : il repère une unité dont le voisinage, unité
comprise, porte plus que sa part du total. Lisez `z` : au-dessus de 1,96, l'unité est un point chaud au seuil de
5 % ; sous -1,96, un point froid. Gi (sans l'unité) répond plutôt à une autre question : les environs d'une unité
sont-ils élevés, quelle que soit la valeur de l'unité elle-même ?

Prenons seize municipalités de la Beauce, tracées en carrés de 0,1° dans une grille de 4 × 4 (numérotées à partir
du sud-ouest), avec une population et un nombre de terrains contaminés fictifs. Le taux de terrains pour
1 000 habitants est élevé dans le coin nord-ouest (Sainte-Marie, Vallée-Jonction, Saint-Joseph-de-Beauce,
Saint-Frédéric) :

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

```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby id munis
super db -attach ~/lake load -q -use munis ~/munis.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from munis | values {id, geometry} | geo_weights_contig 'mq', true | load geo_weights"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -o /dev/null -c "from geo_weights | where wid == 'mq' | geo_weights_row | values {...this, wid:'mq_w'} | load geo_weights"
super db -attach ~/lake -s -c "from geo_weights | where wid == 'mq_w' | count()"
```
```mdtest-output
84
```

`mq` contient les voisins par contiguïté de type reine (pondérations de 1) ; `mq_w` contient les mêmes voisins, avec des pondérations standardisées par ligne.

---

**Points chauds de terrains contaminés.** Calculons le Gi* du taux avec les pondérations binaires `mq`, et gardons seulement les unités significatives :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_gi_star 'mq'
  | where abs(z) > 1.96
  | join (from munis) as {g, m} on g.id == m.id
  | values {name:m.name, z:round(g.z * 100) / 100, spot:g.z > 0 ? 'hot' : 'cold'} | sort -r z"
```
```mdtest-output
{name:"Sainte-Marie",z:3.65,spot:"hot"}
{name:"Vallée-Jonction",z:3.12,spot:"hot"}
{name:"Saint-Joseph-de-Beauce",z:2.78,spot:"hot"}
{name:"Saint-Frédéric",z:2.21,spot:"hot"}
{name:"Saint-Théophile",z:-2.14,spot:"cold"}
```

Les quatre municipalités du coin nord-ouest forment le point chaud. Saint-Théophile (3), au sud, forme un point
froid : son voisinage porte moins que sa part.

---

**Classer chaque municipalité pour une carte**, selon les trois niveaux de confiance usuels :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_gi_star 'mq'
  | values {id, class:z > 2.58 ? 'hot 99 %' : z > 1.96 ? 'hot 95 %' : z > 1.65 ? 'hot 90 %' : z < -1.96 ? 'cold 95 %' : 'none'}
  | aggregate ids:=collect(id) by class | sort class"
```
```mdtest-output
{class:"cold 95 %",ids:[3]}
{class:"hot 95 %",ids:[10]}
{class:"hot 99 %",ids:[9,13,14]}
{class:"none",ids:[1,2,4,5,6,7,8,11,12,15,16]}
```

---

**Les environs d'une municipalité sont-ils élevés ?** Gi exclut l'unité elle-même : il indique si les voisins de
Saint-Frédéric (10) et de Saint-Théophile (3) portent des valeurs élevées, quel que soit le taux de ces deux
municipalités :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "
  from munis | values {id, v:1000.0 * sites / pop} | geo_gi 'mq_w'
  | where id in [10, 3] | values {id, z:round(z * 100) / 100}"
```
```mdtest-output
{id:3,z:-2.11}
{id:10,z:2.01}
```

Les voisins de Saint-Frédéric portent des valeurs élevées (z 2,01), et ceux de Saint-Théophile, des valeurs basses (z -2,11).
