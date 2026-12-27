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
géométrie, une erreur enregistrée dans une couche typée) est écartée de la superposition et donne sa ligne, avec l'erreur
comme géométrie, après les résultats (celles de A, puis celles de B, par fid).  Un côté resté sans polygone donne le résultat
de l'autre côté seul : rien pour une intersection, A pour une différence, l'union de l'autre côté pour une union.

Bibliothèque : `geo-overlay.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq` et `geo-build.spq`), et le script pilote
`scripts/geo-overlay.sh`, qui exécute ses étapes sur une base de données jetable, puis [geo_build](geo_build.md) pour les
anneaux.  Équivalents : PostGIS `ST_Intersection`, `ST_Difference`, `ST_Union` (et son agrégat), `ST_SymDifference`.

## Description {#description}

Les quatre opérations sont la même machine avec une dernière règle différente.  Tout est en SuperSQL : aucune fonction
native, pas de GEOS, et chaque étape est une requête sur des couches entières (aucune boucle sur les polygones, aucune
fonction récursive) ; elles s'exécutent sur le moteur expérimental de SuperDB (voir [Installation](../../getting-started/install.md)).

**Pourquoi c'est difficile.**  Les coordonnées sont des entiers sur une grille de 1e-7 degré (environ 1 cm) : c'est ce qui
rend chaque test exact.  Mais le point où deux arêtes se croisent tombe rarement sur la grille, et l'arrondir déplace un peu
les deux arêtes.  Deux morceaux de frontière qui devraient coïncider et s'annuler se manquent alors d'un centimètre, et les
anneaux se dérèglent.  Sur des couches réelles, l'arrondi seul donne des paires vides et des polygones invalides.

**L'arrondi par alignement** (*snap rounding*, Hobby 1999, ce que fait GEOS).  Chaque sommet et chaque croisement arrondi
est un *pixel chaud*, le carré unité autour d'un point de la grille.  Chaque segment qui traverse un pixel chaud est plié
pour passer par son centre.  Après cela, deux segments ne se rencontrent qu'à des extrémités communes, ou coïncident
exactement.  Le carré est semi-ouvert (seulement ses bords gauche et inférieur, Guibas et Marimont 1995), pour que chaque
point soit dans exactement un pixel : avec des carrés fermés, une diagonale d'une cellule de la grille traversait les quatre
pixels de la cellule, dont deux au même endroit le long de la diagonale, et les deux diagonales d'une même cellule se
croisaient encore après l'alignement.

**Classement par côtés.**  Pour chaque segment aligné distinct et chaque polygone X à proximité :
- *droite* : le nombre d'enroulement de X à droite du segment, obtenu en déplaçant le milieu d'un pas infiniment petit vers
  la droite (la perturbation symbolique de [geo_intersection_area](../operators/geo_intersection_area.md)) et en comptant
  les arêtes de X qui croisent le rayon issu de ce point, +1 en montant et −1 en descendant ;
- *gauche* : droite plus le compte net des morceaux de X lui-même le long du segment (+1 dans le même sens, −1 en sens
  inverse).

X est présent quand son nombre est supérieur à 0 : pour un polygone valide, les nombres valent 0 et 1.  Des nombres
d'enroulement et non la parité des croisements, parce qu'eux seuls rendent *gauche = droite + net* vrai sur toute entrée :
chaque face a alors une seule valeur, et la frontière du résultat est toujours fermée, même pour un polygone dont les
anneaux se croisent ou se chevauchent (avec la parité, un trou hors de son anneau extérieur donnait une frontière ouverte).

Une pointe sans largeur, ce que l'arrondi fait des languettes laissées par le découpage, donne deux morceaux opposés : un
compte net de 0, le même des deux côtés, et la pointe disparaît.  Un segment est sur la frontière d'un résultat quand le
résultat diffère de ses deux côtés, par exemple `(left(a) and left(b)) != (right(a) and right(b))` pour une intersection ;
il prend le sens qui laisse le résultat à sa gauche.  [geo_build](geo_build.md) transforme ces segments en anneaux, puis en
polygones avec leurs trous.

**Étapes**, chacune une requête qui charge une table :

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

Les paires viennent des cellules de la grille (une jointure d'égalité), jamais d'un produit cartésien, qui garderait en
mémoire toutes les paires de polygones à la fois.

Vérifiées par rapport à GEOS sur des couches réelles, les quatre opérations donnent des polygones valides dont les
superficies concordent avec celles de GEOS à quelques mètres carrés près sur des centaines de kilomètres carrés.  Les écarts
sont des languettes de 1e-7 degré que GEOS et l'arrondi par alignement tranchent différemment.

Différences avec PostGIS :
- le résultat est sur la grille de 1e-7 degré, et chaque sommet des entrées situé sur la frontière du résultat est conservé
  (une frontière droite peut garder les sommets où un voisin la rejoignait) ;
- `ST_Intersection` de deux polygones qui ne font que se toucher renvoie leur ligne ou leur point commun ; ici, une telle
  paire n'a aucune ligne (polygones seulement) ;
- `ST_Union` est ici l'union de tout, comme l'agrégat `ST_Union(geometry)` ; pour une union par groupe, exécutez-la par
  groupe ;
- un résultat vide n'a aucune ligne (PostGIS renvoie une géométrie vide).

## Exemples {#examples}

---

Deux carrés voisins dans A, et un carré de B par-dessus leur côté commun :

```mdtest-input a.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.002,0],[0.002,0.002],[0,0.002],[0,0]]]}}
{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[0.002,0],[0.004,0],[0.004,0.002],[0.002,0.002],[0.002,0]]]}}
```
```mdtest-input b.json
{"fid":7,"geometry":{"type":"Polygon","coordinates":[[[0.001,0.001],[0.003,0.001],[0.003,0.003],[0.001,0.003],[0.001,0.001]]]}}
```

L'intersection, un polygone par paire :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh intersection ~/a.json ~/b.json ~/i.bsup 2> /dev/null
super -s -c "values {a, b, ring:geometry.coordinates[0][0]}" ~/i.bsup
```
```mdtest-output
{a:1,b:7,ring:[[0.001,0.001],[0.002,0.001],[0.002,0.002],[0.001,0.002],[0.001,0.001]]}
{a:2,b:7,ring:[[0.002,0.001],[0.003,0.001],[0.003,0.002],[0.002,0.002],[0.002,0.001]]}
```

Chaque ligne est le quart de B situé sur un carré de A ; les deux partagent le côté x = 0,002, puisque chaque paire est
construite séparément et que rien ne les dissout.  La moitié supérieure de B ne rencontre aucun polygone de A : elle ne
figure dans aucune ligne.

---

Ce qui reste de chaque carré de A :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh difference ~/a.json ~/b.json ~/d.bsup 2> /dev/null
super -s -c "values {a, ring:geometry.coordinates[0][0]}" ~/d.bsup
```
```mdtest-output
{a:1,ring:[[0.,0.],[0.002,0.],[0.002,0.001],[0.001,0.001],[0.001,0.002],[0.,0.002],[0.,0.]]}
{a:2,ring:[[0.002,0.],[0.004,0.],[0.004,0.002],[0.003,0.002],[0.003,0.001],[0.002,0.001],[0.002,0.]]}
```

---

L'union de A seule (B vaut `-`) : les deux carrés se dissolvent en un rectangle ; le côté commun disparaît, mais ses
extrémités restent :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh union ~/a.json - ~/u.bsup 2> /dev/null
super -s -c "values geometry.coordinates" ~/u.bsup
```
```mdtest-output
[[[[0.,0.],[0.002,0.],[0.004,0.],[0.004,0.002],[0.002,0.002],[0.,0.002],[0.,0.]]]]
```

---

La différence symétrique : le haut de B, et A sans B (deux polygones) :

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh symdifference ~/a.json ~/b.json ~/x.bsup 2> /dev/null
super -s -c "unnest geometry.coordinates | values len(this[0]) - 1" ~/x.bsup
```
```mdtest-output
10
5
```

Les nombres sont les sommets de chaque polygone.  A sans B est un U à 8 coins, plus l'extrémité (0,002 ; 0) du côté commun
de A et le point (0,002 ; 0,001) où ce côté rencontrait B ; le haut de B a 4 coins plus (0,002 ; 0,002).  Les deux
polygones se touchent en (0,001 ; 0,002) et en (0,003 ; 0,002) seulement.

---

Une entrée invalide : le polygone 2 a un trou (le triangle du polygone 1) hors de son anneau extérieur.  Le nombre
d'enroulement du polygone 2 dans le triangle vaut −1 ; le triangle n'en fait donc pas partie, comme dans GEOS, et la
différence symétrique avec un grand carré sort fermée : le carré avec deux trous, et le triangle, laissé par le trou du
polygone 1 :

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

![Carte de l'Estrie : les aires protégées découpées par les limites municipales, colorées selon la désignation (parcs nationaux, conservation en terres privées, autres désignations) ; Kingsbury protégée à 52 %, Orford à 40 % et Stornoway à 25 %](../../images/maps/protected-areas-estrie.svg)

<small>Données : Registre des aires protégées et des AMCE au Québec, ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25. Modifié : géométrie et désignation seulement.</small><br>
<small>Limites : Découpages administratifs (SDA), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small><br>
<small>Hydrographie : Géobase du réseau hydrographique du Québec (GRHQ), ministère des Ressources naturelles et des Forêts (gouvernement du Québec), par Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Consulté le 2026-12-25.</small>

En Estrie, 485 km² sur 12 766 km² sont protégés (3,8 %), surtout dans deux parcs nationaux (Mont-Orford et
Mont-Mégantic) et dans un semis de petites réserves en terres privées à l'ouest ; Orford est protégée à 40 %, et la petite
municipalité de Kingsbury à 52 %.  Les aires protégées se chevauchent (un parc peut aussi être un habitat faunique) ; la
part d'une municipalité vient donc de l'union des aires, découpée par la municipalité : deux superpositions.  La carte en
trace une troisième, les aires découpées par les municipalités, pour que chaque morceau garde la désignation de son aire.

La part de trois municipalités, sur les extraits de `data/` :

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

La carte est tracée par [`scripts/maps/overlay-protected.sh`](../../scripts/maps/overlay-protected.sh) (`sh
doc/book-spatial/src/scripts/maps/overlay-protected.sh data map.svg` à la racine du dépôt, environ 7 s), à partir
des extraits que [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) écrit dans `data/`.
