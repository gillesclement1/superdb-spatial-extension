# geo_simplify {#geo_simplify}

*Opérateur*

Simplifie, selon l'algorithme de Douglas-Peucker, des lignes et des couches de polygones, tout en préservant les
frontières communes

## Synopsis {#synopsis}

```
spatial.dp_start
spatial.dp_round <tol>, <metres>
spatial.dp_vertices
spatial.dp_degrees
spatial.dp_chains
spatial.dp_kept_points
spatial.dp_rebuild
spatial.dp_segments
spatial.dp_cells <offs>
spatial.dp_conflicts
spatial.dp_loops
spatial.dp_swallow <offs>
```
```
spatial.dp_start   entrée: {c: int64, fr: int64, coordinates: [[float64, float64]]}   (une chaîne)
               sortie: lignes d'état {c, k, u, v, s, e, su, sv, eu, ev, fr, keep, drop}
spatial.dp_round   entrée: lignes d'état dont keep et drop sont faux
               sortie: les lignes d'état suivantes, les sommets nouvellement conservés (keep), les sommets retirés (drop)
```

Bibliothèque : `geo-simplify.spq` (après `geo-types.spq` et `geo-rel.spq`). Équivalents PostGIS :
`ST_Simplify(geom, tolerance)` pour les lignes, `ST_SimplifyPreserveTopology` et `ST_CoverageSimplify` pour les
couches de polygones.

## Description {#description}

### Lignes : des passes successives plutôt que la récursion {#lines-rounds-instead-of-recursion}

L'algorithme de Douglas-Peucker conserve les deux extrémités d'une ligne. Il recherche ensuite le sommet le plus
éloigné du segment qui les relie, le conserve si sa distance dépasse la tolérance, puis applique le même traitement à
chaque moitié. Les fonctions SuperSQL
peuvent être récursives, mais seulement sur des valeurs : il faudrait placer toute une couche dans un seul tableau, ce
qui devient lent à cette échelle. Chaque niveau de la récursion devient donc une *passe*, c'est-à-dire une requête sur
une table d'état :
- `spatial.dp_start` transforme chaque chaîne `{c, fr, coordinates}` en une ligne par sommet, avec le segment `[s, e]`
  qui contient ce sommet (au départ, la chaîne entière). Les deux extrémités sont produites avec `keep` vrai ;
- `spatial.dp_round <tol>, <metres>` mesure la distance de chaque sommet à son segment, avec la formule et l'ordre des
  opérations de `Distance::pointToSegment` de GEOS. Pour chaque segment, il retient le sommet le plus éloigné (le
  premier en cas d'égalité, comme GEOS) et coupe le segment à cet endroit si la distance dépasse `<tol>`, ou si `fr`,
  le nombre de coupures forcées restantes, est positif. Sinon, il retire les sommets du segment (`drop` vrai, avec le
  segment qui les remplace).

Les passes s'arrêtent dès qu'une passe n'a plus d'entrée (« empty transaction ») : il y en a autant que de niveaux dans
la récursion de GEOS. Les sommets conservés sont les lignes `keep` de toutes les passes. `<tol>` s'exprime en degrés, ou
en mètres lorsque `<metres>` est vrai ; la distance se mesure alors dans un repère local mis à l'échelle par les rayons
de courbure de WGS 84 au sommet. Les sommets conservés sont les mêmes qu'avec `ST_Simplify` de GDAL (GEOS).

### Couches de polygones : une seule simplification par frontière commune {#polygon-layers-each-shared-boundary-simplified-once}

La simplification de chaque polygone pris isolément crée des interstices et des chevauchements entre voisins. La
procédure découpe donc la couche en *chaînes* et simplifie chacune une seule fois :
- `spatial.dp_vertices` énumère les sommets de chaque anneau sur la grille de 1e-7 degré, sans les sommets répétés. Une
  géométrie nulle ou vide n'en produit aucun. Une valeur qui n'est pas une géométrie valide, ou d'un autre type,
  produit une ligne d'erreur `{message, on}` : `spatial.dp_degrees` et `spatial.dp_chains` l'écartent, comme la jointure des
  chaînes plus bas (`where not is_error(this)`), et `spatial.dp_rebuild` la renvoie telle quelle, après les polygones ;
- `spatial.dp_degrees` dénombre les voisins distincts de chaque point dans toute la couche. Un point qui n'a pas exactement
  2 voisins est un *nœud* : un endroit où trois polygones se rencontrent, ou bien où une frontière commune prend fin ;
- `spatial.dp_chains` coupe les anneaux aux nœuds et ne conserve qu'une fois chaque chaîne, dans un sens canonique ; un
  anneau sans nœud forme une chaîne fermée. Les coupures forcées (`fr`) empêchent les petits anneaux de dégénérer ;
- les chaînes sont ensuite traitées par les passes ;
- `spatial.dp_kept_points` donne les points que leur chaîne conserve (les nœuds sont toujours conservés), et
  `spatial.dp_rebuild` réduit les sommets de chaque polygone à ces points. Deux voisins conservent ainsi exactement les
  mêmes sommets sur leur frontière commune. `spatial.dp_rebuild` construit ses MultiPolygons à partir de ces nombres : il
  renvoie donc la forme typée, comme les constructeurs (voir
  [Ce que renvoient les constructeurs](../../migration-2.0.md#what-the-constructors-return)).

Des segments simplifiés peuvent encore se croiser, ou englober un petit anneau. Les opérateurs de réparation
détectent ces cas :
- `spatial.dp_segments` et `spatial.dp_cells <offs>` placent chaque segment simplifié dans des cellules carrées ;
  `spatial.dp_conflicts` donne ensuite les segments qui en croisent ou en touchent un autre ailleurs qu'en une extrémité
  commune (tests d'orientation exacts en `int64`, par une autojointure de la table `geo_dp_cel`) ;
- `spatial.dp_loops` et `spatial.dp_swallow <offs>` donnent les segments dont la partie retirée, refermée par le segment,
  entoure le début d'une autre chaîne.

Les sommets que ces segments ont retirés sont soumis de nouveau aux passes, avec une coupure forcée et une tolérance
divisée par 4, jusqu'à cinq fois ; au-delà, les segments restent entiers. `<offs>` est le tableau `[0, 1, …, 4095]`.
Aucun script ne couvre l'ensemble de la procédure : les exemples ci-dessous en exécutent les étapes depuis le shell
(les tables, les passes, la reconstruction et les contrôles), et il revient à l'appelant de répéter les passes et les
réparations.

Différences avec PostGIS :
- les passes sont des requêtes pilotées par une boucle shell, et non un seul appel de fonction ;
- les coordonnées doivent être des `float64`. Avec des coordonnées entières (un fichier GeoJSON où une coordonnée
  s'écrit `4` au lieu de `4.0`), la formule de distance divise des entiers et donne un résultat faux. Convertissez-les
  d'abord, ou écrivez-les avec des décimales ;
- la version pour les polygones se rapproche le plus de `ST_CoverageSimplify` (chaque frontière commune simplifiée
  une seule fois), avec le critère de Douglas-Peucker. Comme chaque frontière commune n'est simplifiée qu'une fois,
  les voisins ne présentent ni interstice ni chevauchement. La boucle de réparation retire les croisements qu'elle
  détecte, et une chaîne encore en conflit après cinq passes reste entière. Ce n'est pas une preuve de validité :
  vérifiez le résultat avec [spatial.validate](geo_validate.md).

## Exemples {#examples}

---

Simplifions une ligne de dix sommets avec une tolérance de 0,5 :

```mdtest-input line.json
{"c":1,"fr":0,"coordinates":[[0.0,0.0],[1.0,0.1],[2.0,-0.1],[3.0,5.0],[4.0,6.0],[5.0,7.0],[6.0,8.1],[7.0,9.0],[8.0,9.0],[9.0,9.0]]}
```

```mdtest-command dir=lib
super db init -q ~/lake
super db -attach ~/lake create -q -orderby c st0
super -o ~/st0.bsup -c "import spatial spatial.dp_start" ~/line.json
super db -attach ~/lake load -q -use st0 ~/st0.bsup
r=0
while :; do
  n=$((r + 1))
  super db -attach ~/lake create -q -orderby c st$n
  super db -attach ~/lake -o /dev/null -c "import spatial
    from st$r | where not keep and not drop | spatial.dp_round 0.5, false | load st$n" 2>/dev/null || break
  r=$n
done
echo "rounds: $r"
super db -attach ~/lake -s -c "fork $(for i in $(seq 0 $r); do printf '(from st%d | where keep) ' $i; done)
  | values {k, u, v} | sort k"
```
```mdtest-output
rounds: 4
{k:0,u:0.,v:0.}
{k:2,u:2.,v:-0.1}
{k:3,u:3.,v:5.}
{k:7,u:7.,v:9.}
{k:9,u:9.,v:9.}
```

Les sommets alignés 4, 5 et 6 (à moins de 0,07 de la ligne) disparaissent, de même que les sommets 1 et 8.

---

Simplifions maintenant, avec une tolérance de 0,1, deux polygones dont la frontière commune est sinueuse :

```mdtest-input two.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.0,0.0],[1.0,0.02],[2.0,-0.02],[3.0,0.01],[4.0,0.0],[4.0,4.0],[2.0,4.05],[0.0,4.0],[0.0,0.0]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.0,0.0],[0.0,-4.0],[4.0,-4.0],[4.0,0.0],[3.0,0.01],[2.0,-0.02],[1.0,0.02],[0.0,0.0]]]]}}
```

La couche se décompose en trois chaînes : la frontière commune, du nœud (0 ; 0) au nœud (4 ; 0), et le reste de chacun
des deux anneaux.

```mdtest-command dir=lib
super db init -q ~/lakep
for t in "fid geo_dp_v" "fid geo_dp_deg" "fid geo_dp_ch" "c geo_dp_keep" "fid geo_dp_pts" "c geo_dp_drop" \
         "c geo_dp_lp" "key geo_dp_cel" "c st0"; do
  super db -attach ~/lakep create -q -orderby $t
done
super -o ~/v.bsup -c "import spatial values {fid, geometry} | spatial.dp_vertices" ~/two.json
super db -attach ~/lakep load -q -use geo_dp_v ~/v.bsup
super db -attach ~/lakep -o /dev/null -c "import spatial from geo_dp_v | spatial.dp_degrees | load geo_dp_deg"
super db -attach ~/lakep -o /dev/null -c "import spatial
  fork (from geo_dp_v | where not is_error(this)) (from geo_dp_deg)
  | join as {V, D} on V.X = D.X and V.Y = D.Y
  | values {...V, node:D.deg != 2}
  | spatial.dp_chains | count {...this, c} | values {c, fr, ch} | load geo_dp_ch"
super db -attach ~/lakep -s -c "from geo_dp_ch | values {fr, chain:[unnest ch | values [x, y]]} | sort chain"
```
```mdtest-output
{fr:1,chain:[[0.,0.],[0.,-4.],[4.,-4.],[4.,0.]]}
{fr:1,chain:[[0.,0.],[0.,4.],[2.,4.05],[4.,4.],[4.,0.]]}
{fr:1,chain:[[0.,0.],[1.,0.02],[2.,-0.02],[3.,0.01],[4.,0.]]}
```

La frontière commune forme une seule chaîne, même si le fid 2 la parcourt dans l'autre sens, de (4 ; 0) à (0 ; 0) :
le sens canonique réunit les deux parcours.

Exécutons les passes sur les chaînes, puis reconstruisons les polygones :

```mdtest-command dir=lib
super db -attach ~/lakep -o /dev/null -c "import spatial from geo_dp_ch | values {c, fr, coordinates:[unnest ch | values [x, y]]} | spatial.dp_start | load st0"
r=0
while :; do
  n=$((r + 1))
  super db -attach ~/lakep create -q -orderby c st$n
  super db -attach ~/lakep -o /dev/null -c "import spatial from st$r | where not keep and not drop | spatial.dp_round 0.1, false | load st$n" 2>/dev/null || break
  r=$n
done
super db -attach ~/lakep -o /dev/null -c "fork $(for i in $(seq 0 $r); do printf '(from st%d | where keep) ' $i; done) | values {c, k} | load geo_dp_keep"
super db -attach ~/lakep -o /dev/null -c "fork $(for i in $(seq 1 $r); do printf '(from st%d | where drop) ' $i; done)
  | values {c, s, e, k, u, v, su, sv, eu, ev} | load geo_dp_drop"
super db -attach ~/lakep -o /dev/null -c "import spatial spatial.dp_kept_points | load geo_dp_pts"
super db -attach ~/lakep -s -c "import spatial spatial.dp_rebuild"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
{fid:1,geometry:{coordinates:[[[[0.,0.],[1.,0.02],[4.,0.],[4.,4.],[2.,4.05],[0.,4.],[0.,0.]]]]}::spatial.MultiPolygon}
{fid:2,geometry:{coordinates:[[[[0.,0.],[0.,-4.],[4.,-4.],[4.,0.],[1.,0.02],[0.,0.]]]]}::spatial.MultiPolygon}
```

Les deux polygones conservent le même sommet (1 ; 0,02) sur leur frontière commune : il n'y a ni interstice ni
chevauchement. Une coupure forcée conserve ce sommet (`fr` vaut 1, puisque la frontière est une chaîne entre deux
nœuds), tout comme le sommet (2 ; 4,05) du côté nord.

---

Appliquons au résultat les contrôles de réparation : aucun segment n'en croise un autre, et aucun n'englobe d'anneau.

```mdtest-command dir=lib
OFFS="[$(seq -s, -f %.0f 0 4095 | sed 's/,$//')]"
super db -attach ~/lakep -o /dev/null -c "import spatial spatial.dp_segments | spatial.dp_cells $OFFS | load geo_dp_cel"
super db -attach ~/lakep -o /dev/null -c "import spatial spatial.dp_loops | load geo_dp_lp"
echo "crossings: $(super db -attach ~/lakep -f line -c 'import spatial spatial.dp_conflicts | aggregate count()')"
echo "swallowed: $(super db -attach ~/lakep -f line -c "import spatial spatial.dp_swallow $OFFS | aggregate count()")"
```
```mdtest-output
crossings: 0
swallowed: 0
```

## Usages courants {#common-uses}

*La carte de cet exemple se trouve dans [Qualité des données](../../geospatial/quality.md#fidelity-and-level-of-detail).*

**Simplifier sans rompre les frontières communes.** `geo_simplify` simplifie chaque chaîne commune une seule fois : les
deux voisins conservent donc les mêmes sommets. Sur les 73 municipalités de la vallée du bas Richelieu, à 100 m et à
500 m, aucun segment de frontière commune n'est rompu. Polygone par polygone, en revanche, 309 et 265 segments sont
rompus, et les chevauchements passent de 66 ha à 369 ha, puis à 2 850 ha. Dans les deux cas, la distance de Hausdorff
maximale entre une municipalité et son contour simplifié reste égale à la tolérance. Voici le résumé produit par le
script de la carte :

```mdtest-command dir=lib
sh ../scripts/maps/simplify-richelieu.sh ../../../../data /dev/null 2>&1 >/dev/null
```
```mdtest-output
{mode:"input",polygons:73,vertices:5839,overlaps_ha:66.4,overlapping_pairs:121}
{mode:"recipe",tol:1,vertices:5823,worst_m:1.,broken:0,overlaps_ha:66.3,crossings:575,swallowed:0}
{mode:"naive",tol:100,vertices:2629,worst_m:100.,broken:309,overlaps_ha:368.9,crossings:13,swallowed:5}
{mode:"naive",tol:500,vertices:1099,worst_m:500.,broken:265,overlaps_ha:2850.4,crossings:10,swallowed:8}
{mode:"recipe",tol:100,vertices:2886,worst_m:100.,broken:0,overlaps_ha:80.4,crossings:219,swallowed:12}
{mode:"recipe",tol:500,vertices:1577,worst_m:499.,broken:0,overlaps_ha:64.2,crossings:114,swallowed:13}
```

Interprétation du résultat :
- `broken` : les segments simplifiés qui longent une frontière commune dans l'entrée et que le voisin n'a pas ;
  chacun ouvre un interstice ou un chevauchement. La méthode naïve retire les coordonnées de grille de chaque polygone
  avant `spatial.dp_degrees`, pour que chaque anneau soit simplifié isolément, comme avec `ST_Simplify` ;
- `overlaps_ha` : la superficie couverte par deux municipalités à la fois
  ([spatial.intersection_area](geo_intersection_area.md) du résultat avec lui-même). L'entrée présente déjà des
  chevauchements, en 121 paires, là où le service cartographique a généralisé les voisins séparément. Ces frontières
  ne sont pas communes sommet par sommet : la procédure y simplifie donc aussi chaque côté isolément ;
- `crossings` et `swallowed` : les contrôles de réparation de la procédure. À 1 m, où presque rien n'est simplifié,
  `spatial.dp_conflicts` trouve déjà 575 segments qui en croisent ou en touchent un autre : ils proviennent des
  chevauchements de l'entrée, et non de la simplification. La carte montre les passes et la reconstruction, sans
  la boucle de réparation ; les segments qui englobent un anneau (12 et 13) sont ceux que cette boucle simplifie de
  nouveau. Pour la méthode naïve, les contrôles examinent chaque polygone isolément.

Le script [`scripts/maps/simplify-richelieu.sh`](../../scripts/maps/simplify-richelieu.sh) produit la carte (`sh
doc/book-spatial/src/scripts/maps/simplify-richelieu.sh data map.svg` à la racine du dépôt) à partir de l'extrait
que [`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) écrit dans `data/`. Pour la distance
maximale, voir [spatial.hausdorffdistance](../functions/st_compare.md#spatialhausdorffdistance).

## Voir aussi {#see-also}

- PostGIS [ST_Simplify](https://postgis.net/docs/ST_Simplify.html),
  [ST_CoverageSimplify](https://postgis.net/docs/ST_CoverageSimplify.html)
- D. Douglas, T. Peucker, *Algorithms for the reduction of the number of points required to represent a digitized
  line or its caricature*, The Canadian Cartographer 10 (1973)
