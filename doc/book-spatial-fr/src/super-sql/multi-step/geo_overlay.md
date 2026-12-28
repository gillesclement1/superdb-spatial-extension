# geo_overlay {#geo_overlay}

*Opération en plusieurs étapes (un script pilote)*

Superposition de polygones : l'intersection, la différence, l'union et la différence symétrique de deux couches, construites sous forme de polygones

## Synopsis {#synopsis}

```
sh scripts/geo-overlay.sh intersection | difference | union | symdifference  A  B  OUTPUT
```
```
entrée A, B: {fid: int64, geometry: Polygon | MultiPolygon}   (degrés ; B peut valoir -, aucune couche)
sortie:      intersection    {a: int64, b: int64, geometry: MultiPolygon}   a ∩ b, chaque paire qui se rencontre
             difference      {a: int64, geometry: MultiPolygon}             a − (union de B), chaque a
             union           {geometry: MultiPolygon}                       union de A et de B, dissoute
             symdifference   {geometry: MultiPolygon}                       (union de A) xor (union de B)
             lignes invalides {a: int64, geometry: error} ({b: …} pour B)  après les résultats
```

Une géométrie qui n'est pas un Polygon ou un MultiPolygon valide (null ou absente, d'un autre genre, qui n'est pas une
géométrie, ou une erreur enregistrée dans une couche typée) est écartée de la superposition. Elle produit tout de même
sa ligne, avec l'erreur pour géométrie, après les résultats (celles de A, puis celles de B, par fid). Si l'un des
côtés n'a plus aucun polygone, le résultat ne dépend que de l'autre côté : rien pour une intersection, A pour une
différence, l'union de l'autre côté pour une union.

Bibliothèque : `geo-overlay.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq` et
`geo-build.spq`), et le script pilote `scripts/geo-overlay.sh`, qui exécute les étapes sur une base de données
jetable, puis appelle [geo_build](geo_build.md) pour construire les anneaux. Équivalents PostGIS : `ST_Intersection`,
`ST_Difference`, `ST_Union` (et son agrégat), `ST_SymDifference`.

## Description {#description}

Les quatre opérations partagent la même mécanique ; seule la dernière règle change. Tout est écrit en SuperSQL, sans
fonction native ni GEOS. Chaque étape est une requête sur des couches entières, sans boucle sur les polygones ni
fonction récursive. Ces requêtes s'exécutent sur le moteur expérimental de SuperDB (voir
[Installation](../../getting-started/install.md)).

**Pourquoi c'est difficile.** Les coordonnées sont des entiers sur une grille de 1e-7 degré (environ 1 cm), ce qui
rend chaque test exact. Mais le point de croisement de deux arêtes tombe rarement sur la grille, et l'arrondir déplace
un peu les deux arêtes. Deux morceaux de frontière qui devraient coïncider et s'annuler se manquent alors d'un
centimètre, et les anneaux se dérèglent. Sur des couches réelles, l'arrondi seul produit des paires vides et des
polygones invalides.

**L'arrondi par alignement** (*snap rounding*, Hobby 1999, la méthode de GEOS). Chaque sommet et chaque croisement
arrondi devient un *pixel chaud*, le carré unité centré sur un point de la grille. Chaque segment qui traverse un
pixel chaud est plié pour passer par son centre. Deux segments ne se rencontrent ensuite qu'à des extrémités
communes, à moins de coïncider exactement. Le carré est semi-ouvert : il ne comprend que ses bords gauche et
inférieur (Guibas et Marimont 1995), si bien que chaque point appartient à un seul pixel. Avec des carrés fermés, une
diagonale d'une cellule de la grille traversait les quatre pixels de la cellule, dont deux au même endroit de la
diagonale, et les deux diagonales d'une même cellule se croisaient encore après l'alignement.

**Le classement par côtés.** Pour chaque segment aligné distinct et chaque polygone X à proximité, on calcule deux
nombres :
- *droite* : le nombre d'enroulement de X à droite du segment. On l'obtient en déplaçant le milieu du segment d'un
  pas infiniment petit vers la droite (la perturbation symbolique de
  [geo_intersection_area](../operators/geo_intersection_area.md)), puis en comptant les arêtes de X qui croisent le
  rayon issu de ce point : +1 pour une arête qui monte, −1 pour une arête qui descend ;
- *gauche* : le nombre de droite, plus le compte net des morceaux de X qui longent le segment (+1 dans le même sens,
  −1 en sens inverse).

X est présent quand son nombre dépasse 0 ; pour un polygone valide, les nombres valent 0 ou 1. On emploie les
nombres d'enroulement plutôt que la parité des croisements, car eux seuls vérifient *gauche = droite + net* sur toute
entrée. Chaque face prend alors une seule valeur, et la frontière du résultat reste toujours fermée, même pour un
polygone dont les anneaux se croisent ou se chevauchent. Avec la parité, un trou situé hors de son anneau extérieur
produisait une frontière ouverte.

L'arrondi transforme en pointes sans largeur les languettes que laisse le découpage. Une telle pointe donne deux
morceaux opposés : leur compte net vaut 0, la valeur est la même des deux côtés, et la pointe disparaît. Un segment
appartient à la frontière d'un résultat quand le résultat diffère de part et d'autre, par exemple
`(left(a) and left(b)) != (right(a) and right(b))` pour une intersection. Il prend alors le sens qui laisse le
résultat à sa gauche. [geo_build](geo_build.md) assemble ensuite ces segments en anneaux, puis en polygones munis de
leurs trous.

**Les étapes.** Chacune est une requête qui charge une table :

| Étape | Opérateur | Table |
|---|---|---|
| segments des deux couches, intérieur à gauche | `geo_overlay_segments` | `geo_oseg` |
| leurs cellules sur la grille de `geo-rel.spq` | `geo_overlay_cells` | `geo_ocell` |
| pixels chauds : les extrémités, et les croisements de segments qui partagent une cellule | `geo_overlay_hot` | `geo_ohot` |
| chaque segment coupé aux pixels chauds qu'il traverse | `geo_overlay_pieces` | `geo_opiece` |
| segments distincts, comptes nets | `geo_overlay_distinct`, `geo_overlay_net` | `geo_odseg`, `geo_onet` |
| les morceaux comme arêtes, pour situer des points | `geo_overlay_edges \| _geo_bands`, `\| _geo_edge_boxes` | `geo_bands`, `geo_boxes` |
| le côté de chaque polygone à proximité, par couche | `geo_overlay_sides 'a'`, `'b'` | `geo_oside` |
| les deux côtés de chaque polygone | `geo_overlay_classify` | `geo_oclass` |
| la frontière du résultat | `geo_overlay_intersection`, `_difference`, `_union`, `_symdifference` | (sortie) |

Les paires proviennent des cellules de la grille (une jointure d'égalité), et jamais d'un produit cartésien, qui
garderait en mémoire toutes les paires de polygones à la fois.

Nous avons vérifié les quatre opérations par rapport à GEOS sur des couches réelles. Elles produisent des polygones
valides, dont les superficies concordent avec celles de GEOS à quelques mètres carrés près, sur des centaines de
kilomètres carrés. Les écarts tiennent à des languettes de 1e-7 degré que GEOS et l'arrondi par alignement tranchent
différemment.

Différences avec PostGIS :
- le résultat se trouve sur la grille de 1e-7 degré, et l'opération conserve chaque sommet des entrées situé sur la
  frontière du résultat (une frontière rectiligne peut ainsi garder les sommets où un voisin la rejoignait) ;
- `ST_Intersection` de deux polygones qui ne font que se toucher renvoie leur ligne ou leur point commun ; ici, une
  telle paire ne produit aucune ligne (polygones seulement) ;
- `ST_Union` réunit ici toutes les géométries, comme l'agrégat `ST_Union(geometry)` ; pour une union par groupe,
  exécutez l'opération groupe par groupe ;
- un résultat vide ne produit aucune ligne (PostGIS renvoie une géométrie vide).

## Exemples {#examples}

---

Prenons deux carrés voisins dans A, et un carré de B posé sur leur côté commun :

```mdtest-input a.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.002,0],[0.002,0.002],[0,0.002],[0,0]]]}}
{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[0.002,0],[0.004,0],[0.004,0.002],[0.002,0.002],[0.002,0]]]}}
```
```mdtest-input b.json
{"fid":7,"geometry":{"type":"Polygon","coordinates":[[[0.001,0.001],[0.003,0.001],[0.003,0.003],[0.001,0.003],[0.001,0.001]]]}}
```

L'intersection produit un polygone par paire :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh intersection ~/a.json ~/b.json ~/i.bsup 2> /dev/null
super -s -c "values {a, b, ring:geometry.coordinates[0][0]}" ~/i.bsup
```
```mdtest-output
{a:1,b:7,ring:[[0.001,0.001],[0.002,0.001],[0.002,0.002],[0.001,0.002],[0.001,0.001]]}
{a:2,b:7,ring:[[0.002,0.001],[0.003,0.001],[0.003,0.002],[0.002,0.002],[0.002,0.001]]}
```

Chaque ligne contient le quart de B situé sur un carré de A. Les deux résultats partagent le côté x = 0,002, puisque
chaque paire est construite séparément et que rien ne les dissout. La moitié supérieure de B ne rencontre aucun
polygone de A ; elle ne figure donc dans aucune ligne.

---

La différence donne ce qui reste de chaque carré de A :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh difference ~/a.json ~/b.json ~/d.bsup 2> /dev/null
super -s -c "values {a, ring:geometry.coordinates[0][0]}" ~/d.bsup
```
```mdtest-output
{a:1,ring:[[0.,0.],[0.002,0.],[0.002,0.001],[0.001,0.001],[0.001,0.002],[0.,0.002],[0.,0.]]}
{a:2,ring:[[0.002,0.],[0.004,0.],[0.004,0.002],[0.003,0.002],[0.003,0.001],[0.002,0.001],[0.002,0.]]}
```

---

L'union de A seule (B vaut `-`) fond les deux carrés en un rectangle : le côté commun disparaît, mais ses extrémités
restent :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh union ~/a.json - ~/u.bsup 2> /dev/null
super -s -c "values geometry.coordinates" ~/u.bsup
```
```mdtest-output
[[[[0.,0.],[0.002,0.],[0.004,0.],[0.004,0.002],[0.002,0.002],[0.,0.002],[0.,0.]]]]
```

---

La différence symétrique donne le haut de B, et A privé de B (deux polygones) :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh symdifference ~/a.json ~/b.json ~/x.bsup 2> /dev/null
super -s -c "unnest geometry.coordinates | values len(this[0]) - 1" ~/x.bsup
```
```mdtest-output
10
5
```

Les nombres comptent les sommets de chaque polygone. A privé de B forme un U à 8 coins, plus l'extrémité (0,002 ; 0)
du côté commun de A et le point (0,002 ; 0,001) où ce côté rencontrait B. Le haut de B compte 4 coins, plus
(0,002 ; 0,002). Les deux polygones ne se touchent qu'en (0,001 ; 0,002) et en (0,003 ; 0,002).

---

Passons à une entrée invalide : le polygone 2 a un trou (le triangle du polygone 1) situé hors de son anneau
extérieur. Dans le triangle, le nombre d'enroulement du polygone 2 vaut −1 ; le triangle ne fait donc pas partie du
polygone, comme dans GEOS. La différence symétrique avec un grand carré ressort fermée : on obtient le carré percé de
deux trous, et le triangle laissé par le trou du polygone 1 :

```mdtest-input h.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.001,0.001],[0.002,0.003],[0.003,0.001],[0.001,0.001]]]}}
{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[0.005,0],[0.006,0],[0.006,0.001],[0.005,0.001],[0.005,0]],[[0.001,0.001],[0.002,0.003],[0.003,0.001],[0.001,0.001]]]}}
```
```mdtest-input k.json
{"fid":9,"geometry":{"type":"Polygon","coordinates":[[[-0.001,-0.001],[0.007,-0.001],[0.007,0.005],[-0.001,0.005],[-0.001,-0.001]]]}}
```
```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh symdifference ~/h.json ~/k.json ~/hk.bsup 2> /dev/null
super -s -c "unnest geometry.coordinates | values [unnest this | values len(this) - 1]" ~/hk.bsup
```
```mdtest-output
[4,4,4]
[3]
```

## Usages courants {#common-uses}

![Carte de l'Estrie : les aires protégées découpées par les limites municipales, colorées selon la désignation (parcs nationaux, conservation en terres privées, autres désignations) ; Kingsbury protégée à 52 %, Orford à 40 % et Stornoway à 25 %](../../images/maps/protected-areas-estrie.svg)

<small>Données : Registre des aires protégées et des AMCE au Québec, ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie et désignation seulement.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

En Estrie, 485 km² sur 12 766 km² sont protégés (3,8 %), surtout dans deux parcs nationaux (Mont-Orford et
Mont-Mégantic) et dans une multitude de petites réserves en terres privées, à l'ouest. Orford est protégée à 40 %, et
la petite municipalité de Kingsbury, à 52 %. Comme les aires protégées se chevauchent (un parc peut aussi être un
habitat faunique), la part d'une municipalité se calcule sur l'union des aires, découpée par la municipalité : il
faut donc deux superpositions. La carte en trace une troisième, les aires découpées par les municipalités, pour que
chaque morceau garde la désignation de son aire.

Calculons la part protégée de trois municipalités, sur les extraits de `data/` :

```mdtest-command dir=lib
super -o ~/ap.bsup -c "values {fid, geometry}" ../../../../data/aires-protegees/estrie.jsonl
super -o ~/m.bsup -c "where name in ['Kingsbury', 'Orford', 'Stornoway'] | values {fid, geometry}" ../../../../data/sda/estrie.jsonl
sh ../scripts/geo-overlay.sh union ~/ap.bsup - ~/u.bsup 2> /dev/null
super -o ~/u1.bsup -c "values {fid:1, geometry}" ~/u.bsup
sh ../scripts/geo-overlay.sh intersection ~/m.bsup ~/u1.bsup ~/mu.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/mu.bsup' | values {...this, side:'p'}
  | join (from '../../../../data/sda/estrie.jsonl') as {p, m} on p.a == m.fid
  | values {name:m.name, km2:round(st_area(p.geometry) / 1e5) / 10,
            share:round(st_area(p.geometry) / st_area(m.geometry) * 1000) / 10}
  | sort -r share"
```
```mdtest-output
{name:"Kingsbury",km2:3.7,share:52.5}
{name:"Orford",km2:58.8,share:39.6}
{name:"Stornoway",km2:46.8,share:25.4}
```

Le script [`scripts/maps/overlay-protected.sh`](../../scripts/maps/overlay-protected.sh) trace la carte (`sh
doc/book-spatial/src/scripts/maps/overlay-protected.sh data map.svg` à la racine du dépôt, environ 7 s), à partir
des extraits que [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) écrit dans `data/`.
