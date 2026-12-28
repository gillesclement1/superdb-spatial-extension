# geo_build {#geo_build}

*Opération en plusieurs étapes (un script pilote)*

Des polygones construits à partir de segments orientés : les anneaux par doublement de pointeurs, puis chaque trou rattaché à son anneau extérieur

## Synopsis {#synopsis}

```
sh scripts/geo-build.sh [-dissolve] SEGMENTS OUTPUT
sh scripts/geo-build.sh -polygons POLYGONS OUTPUT
```
```
entrée SEGMENTS: {g: any, x1: int64, y1: int64, x2: int64, y2: int64}   (grille de 1e-7 degré, intérieur à gauche)
entrée POLYGONS: {g: any, geometry: Polygon | MultiPolygon}              (degrés)
sortie:          {g, geometry: MultiPolygon}                             (degrés, une par g)
                 avec -polygons, {g, geometry: error}, après les polygones, pour une géométrie null ou absente,
                 non valide, vide ou qui n'est pas un polygone
```

Bibliothèque : `geo-build.spq` (avec `geo-types.spq`, `geo.spq` et `geo-rel.spq`), et le script pilote
`scripts/geo-build.sh`, qui exécute les étapes sur une base de données jetable. Cette opération constitue la
dernière étape de [geo_overlay](geo_overlay.md). Aucune fonction PostGIS ne lui correspond à elle seule ;
`ST_Polygonize`, `ST_BuildArea` et `ST_MakePolygon` s'en approchent le plus.

## Description {#description}

Les segments forment la frontière du résultat et laissent tous l'intérieur à leur gauche : les anneaux extérieurs
tournent dans le sens antihoraire, les trous dans le sens horaire. `g` désigne le résultat auquel appartient chaque
segment, et chaque `g` produit un MultiPolygon. Avec `-dissolve`, un segment et son inverse exact dans le même `g`
s'annulent d'abord : le côté commun à deux voisins disparaît, ce qui donne l'union d'une couverture. Avec
`-polygons`, les segments viennent des polygones eux-mêmes (un aller-retour qui sert aux tests).

Suivre un anneau point par point exigerait une boucle. Ici, chaque étape est plutôt une requête qui porte sur tous
les segments à la fois :

1. **successeur** : le segment suivant commence là où chaque segment finit. Si plusieurs segments partent du même
   point (deux anneaux qui se rencontrent en un sommet), on retient celui qui tourne le plus à gauche, pour que
   chaque anneau garde son propre intérieur ;
2. **étiquette** : chaque segment prend la plus petite étiquette de son successeur, puis saute au successeur de son
   successeur (*doublement de pointeurs*), jusqu'à ce que plus rien ne change. Chaque segment connaît alors le plus
   petit identifiant de son anneau ; il faut pour cela environ log₂ de la longueur de l'anneau tours (20 pour un
   million de segments) ;
3. **pincements** : en tournant à gauche, on suit les faces. Un trou qui touche son anneau extérieur (ou un autre
   trou) en un sommet ressort donc sous la forme d'un seul anneau qui se touche lui-même, ce qui n'est pas un anneau
   valide. Là où un anneau passe k > 1 fois par le même sommet, chacun de ses k segments entrants y prend plutôt le
   segment sortant du même anneau qui tourne le plus à droite. L'anneau se divise ainsi en k anneaux (un anneau
   extérieur et un trou, ou deux trous), comme dans GEOS, et ces anneaux reçoivent une nouvelle étiquette. Les
   anneaux qui touchent d'autres anneaux ne changent pas : deux anneaux extérieurs qui se rencontrent en un sommet
   restent deux polygones ;
4. **rang** : chaque anneau est coupé juste avant son étiquette, et les mêmes sauts additionnent la distance jusqu'à
   la coupure ;
5. **anneaux** : les points sont rangés dans l'ordre des rangs ; la superficie signée (exacte, en entiers) distingue
   les anneaux extérieurs des trous ;
6. **trous** : chaque trou rejoint le plus petit anneau extérieur du même `g` qui contient l'un de ses points
   ([geo_locate](../operators/geo_locate.md)).

| Étape | Opérateur | Table |
|---|---|---|
| segments, identifiants | `geo_build_cancel` (avec `-dissolve`), `geo_build_segments` (avec `-polygons`) | `geo_bseg` |
| successeur | `geo_build_succ` | `geo_bnode` |
| un tour d'étiquettes, jusqu'à ce que rien ne change | `geo_build_lab_round` | `geo_bnode`, remplacée |
| anneaux coupés à leurs pincements, étiquetés de nouveau | `geo_build_split`, `geo_build_lab_round` | `geo_bnode`, remplacée |
| coupure, puis un tour de rangs, jusqu'à ce que rien ne change | `geo_build_cut`, `geo_build_rank_round` | `geo_bnode`, remplacée |
| anneaux | `geo_build_rings` | `geo_brings` |
| trous rattachés aux anneaux extérieurs | `geo_prepare_locate`, `geo_locate` | `geo_bholes` |
| polygones | `geo_build_polygons` | (sortie) |

Un segment sans successeur révèle une frontière ouverte. Il s'agit d'une erreur dans les segments : le script la
signale au lieu de la masquer comme un interstice. Il vérifie aussi que chaque segment aboutit dans un seul anneau,
et s'arrête dans le cas contraire.

Avec `GEO_RECURSIVE=1` (sur une compilation de SuperDB qui offre `get()`), les étapes 2, 4 et 5 se réduisent à une
seule requête récursive (`geo-build-rec.spq`). Chaque segment parcourt son anneau jusqu'à rencontrer une clé plus
petite ou à revenir à lui-même ; dans ce dernier cas, il devient le segment de tête. Chaque segment de tête parcourt
ensuite son anneau une dernière fois pour en recueillir les points. Le même `geo_build_split` coupe les anneaux qui
passent plus d'une fois par un sommet, et seuls leurs segments sont parcourus de nouveau. Comme SuperDB arrête une
récursion après 10 000 appels d'une fonction, les parcours avancent par tranches de 2 000 pas, à raison d'un appel
externe par tranche ; un anneau peut ainsi compter jusqu'à 20 millions de segments. Un `g` dont le graphe des
successeurs est dégénéré n'a pas d'anneaux bien définis : un segment y a deux prédécesseurs, parce que des anneaux
se touchent dans le mauvais sens ou que la frontière ne se résume pas à un ensemble de cycles. Le script confie
alors ses segments aux tours, pour que les deux variantes produisent la même sortie.

Les régions dissoutes à partir des frontières de leurs polygones membres ressortent valides, et leurs superficies
concordent avec celles de la référence à 1e-12 près.

## Exemples {#examples}

---

Prenons deux carrés qui partagent un côté, dans un même résultat `u` (coordonnées sur la grille de 1e-7 degré). Sans
`-dissolve`, le côté commun demeure et les deux carrés restent séparés :

```mdtest-input s.json
{"g":"u","x1":0,"y1":0,"x2":20000,"y2":0}
{"g":"u","x1":20000,"y1":0,"x2":20000,"y2":20000}
{"g":"u","x1":20000,"y1":20000,"x2":0,"y2":20000}
{"g":"u","x1":0,"y1":20000,"x2":0,"y2":0}
{"g":"u","x1":20000,"y1":0,"x2":40000,"y2":0}
{"g":"u","x1":40000,"y1":0,"x2":40000,"y2":20000}
{"g":"u","x1":40000,"y1":20000,"x2":20000,"y2":20000}
{"g":"u","x1":20000,"y1":20000,"x2":20000,"y2":0}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh ~/s.json ~/s.bsup 2> /dev/null
super -s -c "values {g, polygons:len(geometry.coordinates)}" ~/s.bsup
```
```mdtest-output
{g:"u",polygons:2}
```

---

Avec `-dissolve`, le côté et son inverse s'annulent ; il ne reste qu'un rectangle :

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -dissolve ~/s.json ~/d.bsup 2> /dev/null
super -s -c "values geometry.coordinates" ~/d.bsup
```
```mdtest-output
type Position=[float64]
[[[[0.,0.]::Position,[0.002,0.]::Position,[0.004,0.]::Position,[0.004,0.002]::Position,[0.002,0.002]::Position,[0.,0.002]::Position,[0.,0.]::Position]]]
```

La sortie s'exprime en degrés (20 000 unités de grille valent 0,002 degré). Les extrémités du côté annulé,
(0,002 ; 0) et (0,002 ; 0,002), restent des sommets : l'annulation retire des segments, mais ne fusionne pas les
segments colinéaires qui subsistent de part et d'autre.

---

Dans un aller-retour, un carré troué garde son trou :

```mdtest-input p.json
{"g":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.001,0.001],[0.001,0.003],[0.003,0.003],[0.003,0.001],[0.001,0.001]]]}}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -polygons ~/p.json ~/p.bsup 2> /dev/null
super -s -c "values {polygons:len(geometry.coordinates), rings:len(geometry.coordinates[0])}" ~/p.bsup
```
```mdtest-output
{polygons:1,rings:2}
```

---

Voyons un trou qui touche son anneau extérieur en un sommet, puis deux trous qui se touchent. Chaque trou forme un
anneau distinct, comme dans GEOS, car un anneau unique qui se toucherait lui-même ne serait pas valide. Deux carrés
qui se rencontrent en un coin restent deux polygones :

```mdtest-input t.json
{"g":"hole-touches-shell","geometry":{"type":"Polygon","coordinates":[[[0,0],[0.002,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.002,0],[0.001,0.002],[0.003,0.002],[0.002,0]]]}}
{"g":"holes-touch","geometry":{"type":"Polygon","coordinates":[[[0,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.002,0.002],[0.001,0.001],[0.001,0.003],[0.002,0.002]],[[0.002,0.002],[0.003,0.003],[0.003,0.001],[0.002,0.002]]]}}
{"g":"shells-touch","geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[0.002,0],[0.002,0.002],[0,0.002],[0,0]]],[[[0.002,0.002],[0.004,0.002],[0.004,0.004],[0.002,0.004],[0.002,0.002]]]]}}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -polygons ~/t.json ~/t.bsup 2> /dev/null
super -s -c "sort g | values {g, rings:[unnest geometry.coordinates | values len(this)]}" ~/t.bsup
```
```mdtest-output
{g:"hole-touches-shell",rings:[2]}
{g:"holes-touch",rings:[3]}
{g:"shells-touch",rings:[1,1]}
```

---

Des segments qui s'annulent tous (un carré et son inverse, avec `-dissolve`) produisent, comme une entrée vide, une
sortie vide, et non une erreur :

```mdtest-input c.json
{"g":"c","x1":0,"y1":0,"x2":20000,"y2":0}
{"g":"c","x1":20000,"y1":0,"x2":20000,"y2":20000}
{"g":"c","x1":20000,"y1":20000,"x2":0,"y2":0}
{"g":"c","x1":20000,"y1":0,"x2":0,"y2":0}
{"g":"c","x1":20000,"y1":20000,"x2":20000,"y2":0}
{"g":"c","x1":0,"y1":0,"x2":20000,"y2":20000}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -dissolve ~/c.json ~/c.bsup 2> /dev/null && echo "exit 0"
super -s -c "aggregate rows:=count()" ~/c.bsup
```
```mdtest-output
exit 0
{rows:0}
```
