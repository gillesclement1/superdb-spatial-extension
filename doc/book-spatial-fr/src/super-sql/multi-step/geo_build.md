# geo_build {#geo_build}

*Opération en plusieurs étapes (un script de pilotage)*

Construction de polygones à partir de segments orientés : formation des anneaux par doublement de pointeurs, puis rattachement de chaque trou à son anneau extérieur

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

Bibliothèque : `geo-build.spq` (avec `geo-types.spq`, `geo.spq` et `geo-rel.spq`), et le script de pilotage
`scripts/geo-build.sh`, qui exécute les étapes sur une base de données temporaire. Cette opération constitue la
dernière étape de [geo_overlay](geo_overlay.md). Aucune fonction PostGIS ne lui correspond exactement ;
`ST_Polygonize`, `ST_BuildArea` et `ST_MakePolygon` en sont les plus proches.

## Description {#description}

Les segments constituent la frontière du résultat et laissent tous l'intérieur à leur gauche : les anneaux
extérieurs sont orientés dans le sens antihoraire, les trous dans le sens horaire. `g` désigne le résultat auquel
appartient chaque segment, et chaque `g` produit un MultiPolygon. Avec `-dissolve`, un segment et son inverse exact
dans le même `g` s'annulent préalablement : le côté commun à deux polygones voisins disparaît, ce qui produit l'union
d'une couverture. Avec `-polygons`, les segments sont extraits des polygones eux-mêmes (un aller-retour qui sert aux
tests).

Parcourir un anneau point par point exigerait une boucle. Ici, chaque étape est plutôt une requête qui porte sur
l'ensemble des segments à la fois :

1. **successeur** : le successeur d'un segment est le segment qui commence au point où il se termine. Si plusieurs
   segments partent du même point (deux anneaux qui se rencontrent en un sommet), l'étape retient celui qui tourne
   le plus à gauche, afin que chaque anneau conserve son propre intérieur ;
2. **étiquette** : chaque segment prend la plus petite étiquette de son successeur, puis pointe vers le successeur de
   son successeur (*doublement de pointeurs*), jusqu'à ce que plus rien ne change. Chaque segment connaît alors le
   plus petit identifiant de son anneau ; il faut pour cela un nombre d'itérations d'environ log₂ de la longueur de
   l'anneau (20 pour un million de segments) ;
3. **pincements** : le choix du segment le plus à gauche suit les faces. Un trou qui touche son anneau extérieur (ou
   un autre trou) en un sommet produit donc un seul anneau qui se touche lui-même, ce qui ne constitue pas un anneau
   valide. Là où un anneau passe k > 1 fois par le même sommet, chacun de ses k segments entrants y prend plutôt pour
   successeur le segment sortant du même anneau qui tourne le plus à droite. L'anneau se divise ainsi en k anneaux
   (un anneau extérieur et un trou, ou deux trous), comme dans GEOS, et ces anneaux reçoivent une nouvelle
   étiquette. Les anneaux qui touchent d'autres anneaux restent inchangés : deux anneaux extérieurs qui se
   rencontrent en un sommet demeurent deux polygones ;
4. **rang** : chaque anneau est coupé juste avant son étiquette, et les mêmes sauts de pointeurs cumulent la distance
   jusqu'à ce point de coupure ;
5. **anneaux** : les points sont ordonnés selon leur rang ; la superficie signée (exacte, calculée en entiers)
   distingue les anneaux extérieurs des trous ;
6. **trous** : chaque trou est rattaché au plus petit anneau extérieur du même `g` qui contient l'un de ses points
   ([spatial.locate](../operators/geo_locate.md)).

| Étape | Opérateur | Table |
|---|---|---|
| segments, identifiants | `spatial.build_cancel` (avec `-dissolve`), `spatial.build_segments` (avec `-polygons`) | `geo_bseg` |
| successeur | `spatial.build_succ` | `geo_bnode` |
| un tour d'étiquettes, jusqu'à ce que rien ne change | `spatial.build_lab_round` | `geo_bnode`, remplacée |
| anneaux coupés à leurs pincements, étiquetés de nouveau | `spatial.build_split`, `spatial.build_lab_round` | `geo_bnode`, remplacée |
| coupure, puis un tour de rangs, jusqu'à ce que rien ne change | `spatial.build_cut`, `spatial.build_rank_round` | `geo_bnode`, remplacée |
| anneaux | `spatial.build_rings` | `geo_brings` |
| trous rattachés aux anneaux extérieurs | `spatial.prepare_locate`, `spatial.locate` | `geo_bholes` |
| polygones | `spatial.build_polygons` | (sortie) |

Un segment sans successeur révèle une frontière ouverte. Il s'agit d'une erreur dans les données d'entrée : le script
la signale au lieu de la masquer comme un interstice. Il vérifie également que chaque segment appartient à un seul
anneau, et s'interrompt dans le cas contraire.

**Variante récursive (expérimentale).** Avec `GEO_RECURSIVE=1` (sur une compilation de SuperDB qui offre `get()`), les
étapes 2, 4 et 5 se réduisent à une seule requête récursive (`geo-build-rec.spq`). Chaque segment parcourt son anneau
jusqu'à rencontrer une clé plus petite ou à revenir à lui-même ; dans ce dernier cas, il devient le segment de tête.
Chaque segment de tête parcourt ensuite son anneau une dernière fois pour en recueillir les points. Le même
`spatial.build_split` coupe les anneaux qui passent plus d'une fois par un sommet, et seuls leurs segments sont parcourus
de nouveau. Comme SuperDB interrompt une récursion après 10 000 appels d'une fonction, les parcours progressent par
tranches de 2 000 pas, à raison d'un appel externe par tranche ; un anneau peut ainsi compter jusqu'à 20 millions de
segments. Un `g` dont le graphe des successeurs est dégénéré n'a pas d'anneaux bien définis : un segment y a deux
prédécesseurs, parce que des anneaux se touchent avec une orientation incorrecte ou que la frontière ne se décompose
pas en un ensemble de cycles. Le script traite alors ces segments par la méthode itérative, afin que les deux
variantes produisent la même sortie.

Les régions dissoutes à partir des frontières de leurs polygones membres sont valides, et leurs superficies
concordent avec celles de la référence à 1e-12 près.

## Exemples {#examples}

---

Soit deux carrés qui partagent un côté, dans un même résultat `u` (coordonnées exprimées sur la grille de 1e-7
degré). Sans `-dissolve`, le côté commun est conservé et les deux carrés demeurent distincts :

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

Avec `-dissolve`, le côté commun et son inverse s'annulent ; il ne reste qu'un rectangle :

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -dissolve ~/s.json ~/d.bsup 2> /dev/null
super -s -c "values geometry.coordinates" ~/d.bsup
```
```mdtest-output
type Position=[float64]
[[[[0.,0.]::Position,[0.002,0.]::Position,[0.004,0.]::Position,[0.004,0.002]::Position,[0.002,0.002]::Position,[0.,0.002]::Position,[0.,0.]::Position]]]
```

La sortie s'exprime en degrés (20 000 unités de grille correspondent à 0,002 degré). Les extrémités du côté annulé,
(0,002 ; 0) et (0,002 ; 0,002), demeurent des sommets : l'annulation retire des segments, mais ne fusionne pas les
segments colinéaires qui subsistent de part et d'autre.

---

Lors d'un aller-retour, un carré troué conserve son trou :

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

Cas d'un trou qui touche son anneau extérieur en un sommet, puis de deux trous qui se touchent. Chaque trou forme un
anneau distinct, comme dans GEOS, car un anneau unique qui se toucherait lui-même ne serait pas valide. Deux carrés
qui se rencontrent en un coin demeurent deux polygones :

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
