# Bancs d'essai {#benchmarks}

| | |
|---|---|
| **Dernière mise à jour** | 2026-12-26 (fin du cycle 11, la dernière campagne) |
| **Mesures** | SuperDB, DuckDB et PostGIS : 2026-12-26, **même jour, même machine**, sous une charge moyenne médiane de 6,1 (voir [Méthode](#method)). Statistique comparée à R : 2026-12-22 |
| **SuperDB** | Moteur Rust de [superdb/super](https://github.com/superdb/super) au commit [`4d8853bce`](https://github.com/superdb/super/commit/4d8853bce), avec les correctifs 1 à 52 de la branche publique [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine), commit [`ec3c2faca`](https://github.com/gillesclement1/super/commit/ec3c2faca) (voir [Moteur](#engine)) |
| **Extension** | la bibliothèque de `main` au commit [`2e42873`](https://github.com/gillesclement1/superdb-spatial-extension/commit/2e42873) |
| **DuckDB** | 2.0.1 avec l'extension `spatial`, 14 fils d'exécution |
| **PostgreSQL** | 19.0 avec PostGIS 3.7.0 (GEOS 3.15.1, PROJ 9.9.0), au plus 2 processus parallèles par requête |
| **Machine** | un portable : Apple M4 Max, 14 cœurs, 36 Go, macOS |

Cette page compare l'extension spatiale pour SuperDB à DuckDB et à PostGIS, famille par famille, sur les mêmes
données et avec les mêmes réponses. Elle s'adresse à deux publics : l'équipe de SuperDB, qui peut y repérer les opérations
auxquelles le moteur consacre l'essentiel de son temps, et les utilisateurs, qui y trouvent la signification des
chiffres pour les [usages courants](#impact-on-common-uses) du livre. Les chiffres proviennent du cycle 11, la dernière
campagne de mesures et d'optimisation du moteur et de la bibliothèque ; le [journal](#log) retrace les campagnes précédentes.

Ces chiffres sont des observations, et non des garanties. Ce sont des médianes de 3 exécutions, sur une machine qui
exécutait d'autres traitements en parallèle : pendant la campagne, la charge moyenne du système a présenté une médiane
de 6,1 sur 14 cœurs, et la machine n'est jamais devenue inactive pendant les deux heures d'attente prévues à cet effet.
Une charge plus élevée ralentit tous les systèmes, mais les rapports varient moins que les temps. Pour SuperDB et DuckDB, le temps
couvre le processus entier, démarrage et bibliothèque compris ; pour PostGIS, il couvre l'instruction seule, sur un
serveur déjà démarré (voir [Méthode](#method)).

## Synthèse par famille {#summary-by-family}

**Rapport** = temps de SuperDB ÷ temps de l'autre système, en temps écoulé. Sous 1, SuperDB est plus rapide.
Chaque rapport est la moyenne géométrique calculée sur les opérations de la famille que les deux systèmes ont
exécutées avec la même réponse sur chaque ligne ; la colonne **Comparées** donne le nombre de ces opérations. Une
même échelle classe les opérations et les familles : **en avance** sous 0,9, **à égalité** de 0,9 à 1,5
inclusivement, **en retard** au-dessus de 1,5. Les totaux additionnent les temps de ces mêmes opérations. Le rapport
de mémoire est la moyenne géométrique des rapports de mémoire de pointe.

La comparaison exclut la lecture et l'écriture des formats autres que GeoJSON et GeoJSONSeq ; convertissez ces
formats avec `ogr2ogr` (voir [Formats de fichiers](super-sql/preparer/formats.md)).

### Contre DuckDB, 14 fils chacun {#against-duckdb-14-threads-each}

| Famille | Opérations mesurées | Comparées | SuperDB, 14 fils (s) | DuckDB, 14 fils (s) | Rapport des temps (moy. géo.) | Rapport de mémoire (moy. géo.) | En avance / à égalité / en retard |
|---|---:|---:|---:|---:|---:|---:|---|
| [Jointures et relations](#joins-and-relations) | 6 | 1 | <span class="bm-ahead">3,46</span> | 13,82 | 0,25 | 4,13 | 1/0/0 |
| [Prédicats](#predicates) | 7 | 6 | <span class="bm-ahead">0,39</span> | 0,66 | 0,61 | 2,35 | 5/1/0 |
| [Voisins et grappes](#neighbours-and-clusters) | 3 | 0 | — | — | — | — | — |
| [Mesures](#measures) | 18 | 9 | <span class="bm-ahead">1,52</span> | 3,45 | 0,58 | 2,25 | 7/1/1 |
| [Transformations](#transformations) | 14 | 6 | <span class="bm-level">0,84</span> | 0,90 | 1,00 | 1,75 | 2/2/2 |
| [Constructeurs et accesseurs](#constructors-and-accessors) | 14 | 13 | <span class="bm-level">1,45</span> | 1,20 | 0,96 | 0,89 | 5/4/4 |
| [Superposition et construction](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Préparation et simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [GeoJSON et GeoJSONSeq](#geojson-and-geojsonseq-reading-and-writing) | 2 | 2 | <span class="bm-behind">3,54</span> | 0,45 | 5,82 | 1,84 | 0/0/2 |
| [Statistique spatiale](#statistics) | 13 | 0 | — | — | — | — | — |
| **Toutes** | 92 | 37 | <span class="bm-ahead">11,20</span> | 20,48 | 0,84 | 1,58 | 20/8/9 |

La couleur du temps de SuperDB suit le rapport des temps de la ligne, sur la même échelle :
<span class="bm-ahead">en avance, sous 0,9</span>, <span class="bm-level">à égalité, de 0,9 à 1,5</span>,
<span class="bm-behind">en retard, au-dessus de 1,5</span>.

### Contre PostGIS, SuperDB sur 2 fils {#against-postgis-superdb-on-2-threads}

Par défaut, PostgreSQL exécute une requête sur au plus 2 processus parallèles ; SuperDB s'exécute donc ici
sur 2 fils.

| Famille | Opérations mesurées | Comparées | SuperDB, 2 fils (s) | PostGIS, ≤ 2 processus (s) | Rapport des temps (moy. géo.) | Rapport de mémoire (moy. géo.) | En avance / à égalité / en retard |
|---|---:|---:|---:|---:|---:|---:|---|
| [Jointures et relations](#joins-and-relations) | 6 | 2 | <span class="bm-ahead">7,92</span> | 44,37 | 0,21 | 6,90 | 2/0/0 |
| [Prédicats](#predicates) | 7 | 7 | <span class="bm-level">1,16</span> | 1,05 | 1,22 | 3,44 | 0/6/1 |
| [Voisins et grappes](#neighbours-and-clusters) | 3 | 2 | <span class="bm-ahead">3,49</span> | 5,89 | 0,59 | 10,45 | 2/0/0 |
| [Mesures](#measures) | 18 | 15 | <span class="bm-ahead">4,23</span> | 6,42 | 0,69 | 2,08 | 8/5/2 |
| [Transformations](#transformations) | 14 | 8 | <span class="bm-level">1,89</span> | 3,23 | 0,99 | 2,21 | 4/1/3 |
| [Constructeurs et accesseurs](#constructors-and-accessors) | 14 | 14 | <span class="bm-level">1,55</span> | 1,42 | 1,18 | 2,50 | 4/2/8 |
| [Superposition et construction](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Préparation et simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [GeoJSON et GeoJSONSeq](#geojson-and-geojsonseq-reading-and-writing) | 2 | 2 | <span class="bm-behind">3,91</span> | 0,92 | 5,16 | 4,72 | 0/0/2 |
| [Statistique spatiale](#statistics) | 13 | 0 | — | — | — | — | — |
| **Toutes** | 92 | 50 | <span class="bm-level">24,15</span> | 63,29 | 0,94 | 2,75 | 20/14/16 |

En résumé :

| Position de SuperDB | Familles |
|---|---|
| En avance sur les deux | [Jointures et relations](#joins-and-relations) : rapport de 0,25 contre DuckDB (1 opération sur 6 comparée), 0,21 contre PostGIS (2 sur 6), de 3 à 8 fois plus rapide sur ces opérations ; [Mesures](#measures) : rapport de 0,58 contre DuckDB (9 sur 18), 0,69 contre PostGIS (15 sur 18) |
| En avance sur PostGIS, non comparé avec DuckDB | [Voisins et grappes](#neighbours-and-clusters) : 0,59 contre PostGIS (2 sur 3) |
| En avance sur DuckDB, à égalité avec PostGIS | [Prédicats](#predicates) : rapport de 0,61 contre DuckDB (6 sur 7), 1,22 contre PostGIS (7 sur 7 ; 6 opérations à égalité, 1 en retard) |
| À égalité (rapport de 0,9 à 1,5) | [Constructeurs et accesseurs](#constructors-and-accessors) : 0,96 contre DuckDB (13 sur 14), 1,18 contre PostGIS (14 sur 14) ; [Transformations](#transformations) : 1,00 (6 sur 14) et 0,99 (8 sur 14) |
| En retard | [GeoJSON et GeoJSONSeq](#geojson-and-geojsonseq-reading-and-writing) : 5,82 contre DuckDB (2 sur 2), 5,16 contre PostGIS (2 sur 2) |
| Non comparées | [Superposition et construction](#overlay-and-build), [Préparation et simplification](#preparation-and-simplification) : les autres systèmes refusent les données non valides ou emploient un autre algorithme ; [Statistique spatiale](#statistics) : comparée avec R |
| Mémoire | SuperDB consomme plus de mémoire dans la plupart des opérations : 1,6 fois celle de DuckDB et 2,8 fois celle de PostGIS, en moyenne géométrique |

## Effet sur les usages courants {#impact-on-common-uses}

Pour chaque famille, cette section indique les **usages courants** du livre qu'elle couvre, ce que l'écart
représente pour eux et, lorsqu'elle a été mesurée, la répartition du temps d'exécution du moteur. Le signalement public
[superdb/super#7879](https://github.com/superdb/super/issues/7879) traite des orientations du moteur. Sous chaque
famille, un tableau replié présente l'ensemble de ses opérations.

### Jointures et relations {#joins-and-relations}

Cette famille couvre [spatial.locate](super-sql/operators/geo_locate.md), [spatial.relate](super-sql/operators/geo_relate.md),
[spatial.de9im_staged](super-sql/operators/geo_de9im.md), les [Prédicats DE-9IM](super-sql/functions/geo9_predicates.md)
et [spatial.intersection_area](super-sql/operators/geo_intersection_area.md) (avec `spatial.area_shares` et
`spatial.length_in`).

6 opérations. Contre DuckDB (1) : 3,46 s contre 13,82 s, rapport de 0,25, mémoire 4,13. Contre PostGIS (2) : 7,92 s contre 44,37 s, rapport de 0,21, mémoire 6,90.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.locate` (point dans un polygone) | 1 M de points × 1 334 polygones | 8,79 | 8,70 | 8,57 | — | — | — | — | 1 663 / — / 1 698 / — |
| `spatial.relate` (intersecte, est dans) | 1 446 × 1 334 polygones | 3,41 | 3,60 | 3,46 | 13,82 | 10,88 | 0,25 | 0,33 | 1 339 / 324 / 1 346 / 246 |
| `spatial.de9im_staged` (matrices) | 1 446 × 1 334 polygones | 3,85 | 4,32 | 4,13 | — | 33,49 | — | 0,13 | 1 628 / — / 1 486 / 171 |
| `spatial.intersection_area` | 1 446 × 1 334 polygones | 8,95 | 9,06 | 8,71 | — | — | — | — | 1 628 / — / 1 486 / — |
| `spatial.area_shares` | 1 446 × 1 334 polygones | 8,96 | 8,97 | 8,70 | — | — | — | — | 1 628 / — / 1 486 / — |
| `spatial.length_in` | 31 688 lignes × 1 334 polygones | 6,17 | 6,46 | 6,27 | — | — | — | — | 1 628 / — / 1 486 / — |

</details>

| | |
|---|---|
| **Résultat** | En avance sur les deux. `spatial.relate` de 1 446 polygones contre 1 334 prend 3,5 s, contre 13,8 s pour DuckDB et 10,9 s pour PostGIS. Les matrices DE-9IM des mêmes paires prennent 4,3 s sur 2 fils, contre 33,5 s pour `ST_Relate` dans PostGIS. |
| **Mémoire** | De 1,3 à 1,6 Go en pointe, contre 0,2 à 0,3 Go. |
| **Non comparées** | `spatial.locate` (0,5 % des points situés autrement sur une frontière), `spatial.intersection_area` et `spatial.area_shares` (dans les deux autres systèmes, GEOS refuse un polygone non valide des données), `spatial.length_in` (10 longueurs sur 34 508 diffèrent). |
| **Répartition du temps** | SuperDB tient ici un net avantage : les opérateurs travaillent sur les tables d'arêtes et de bandes que [spatial.prepare](super-sql/operators/geo_prepare.md) enregistre dans la base de données. Les temps incluent cette préparation. Ces opérateurs s'exécutent sur un seul fil : le temps reste à peu près le même sur 1, 2 et 14 fils. |
| **Pour les usages courants** | C'est pour mettre en relation deux couches entières (les parcs qui croisent une limite de comté, les zones qui partagent une frontière) que l'extension est la plus rapide, sur les opérations comparées ici (`spatial.relate`, `spatial.de9im_staged`) ; les superficies d'intersection ne sont pas comparées. Prévoyez environ 2 Go de mémoire pour des couches de quelques milliers de polygones. |

### Prédicats {#predicates}

Cette famille couvre les [Prédicats](super-sql/functions/st_predicates.md) (`spatial.intersects`, `spatial.contains`,
`spatial.within`, `spatial.covers`, `spatial.disjoint`…), [spatial.dwithin](super-sql/functions/st_measures.md#spatialdwithin), ainsi que
`spatial.isclosed` et `spatial.isempty`, tirées des [Accesseurs](super-sql/functions/st_accessors.md).

7 opérations. Contre DuckDB (6) : 0,39 s contre 0,66 s, rapport de 0,61, mémoire 2,35. Contre PostGIS (7) : 1,16 s contre 1,05 s, rapport de 1,22, mémoire 3,44.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.intersects`, point × polygone | 50 000 paires point × polygone | 0,11 | 0,08 | 0,07 | 0,12 | 0,064 | 0,58 | 1,25 | 206 / 76 / 161 / 45 |
| `spatial.contains`, point × polygone | 50 000 paires point × polygone | 0,10 | 0,07 | 0,06 | 0,12 | 0,064 | 0,50 | 1,09 | 204 / 75 / 166 / 45 |
| `spatial.within`, point × polygone | 50 000 paires point × polygone | 0,10 | 0,07 | 0,07 | 0,12 | 0,060 | 0,58 | 1,17 | 203 / 74 / 168 / 52 |
| `spatial.covers`, point × polygone | 50 000 paires point × polygone | 0,10 | 0,07 | 0,06 | 0,12 | 0,064 | 0,50 | 1,09 | 212 / 76 / 165 / 46 |
| `spatial.disjoint`, point × polygone | 50 000 paires point × polygone | 0,10 | 0,07 | 0,07 | 0,12 | 0,063 | 0,58 | 1,11 | 208 / 76 / 165 / 45 |
| `spatial.dwithin`, point × polygone, 1 000 m | 50 000 paires point × polygone | 0,99 | 0,75 | 0,51 | — | 0,709 | — | 1,06 | 381 / — / 225 / 49 |
| `spatial.isclosed`, `spatial.isempty` | 13 340 lignes | 0,07 | 0,05 | 0,06 | 0,06 | 0,025 | 1,00 | 2,00 | 109 / 100 / 107 / 48 |

</details>

| | |
|---|---|
| **Résultat** | Sans aucun rectangle englobant enregistré, les 50 000 paires point × polygone prennent de 0,10 à 0,11 s sur 1 fil, de 0,07 à 0,08 s sur 2 et de 0,06 à 0,07 s sur 14 : soit un temps inférieur à celui de DuckDB (0,12 s), et de 1,1 à 1,25 fois le temps de PostGIS (0,06 s). `spatial.dwithin` à 1 000 m prend 0,51 s sur 14 fils et 0,75 s sur 2, contre 0,71 s pour PostGIS. |
| **Répartition du temps** | La bibliothèque prépare chaque polygone une seule fois, par une fonction à un seul argument que le moteur évalue une fois par valeur distincte (correctif 24). Elle classe les arêtes selon les bandes horizontales qu'elles intersectent, et un point ne teste que les arêtes de sa bande, trouvée par recherche dichotomique (`search_sorted`, correctif 25). Depuis le correctif 31, le moteur prépare les polygones sur plusieurs fils : les prédicats tirent donc de nouveau parti des fils. |
| <a id="bbox"></a>**Rectangle englobant enregistré** | Non utilisé dans cette campagne. Le 2026-12-24, avec le rectangle englobant enregistré par [spatial.addbbox](super-sql/functions/st_bbox.md#the-stored-bounding-box), les mêmes paires prenaient 0,08 s : le rectangle permet de conclure, pour un point situé à l'extérieur, sans parcourir les anneaux, mais n'apporte rien pour un point situé à l'intérieur (ici, 20 points sur 50 000 sont dans leur polygone). |
| **Pour les usages courants** | Filtrer des paires formées d'un point et d'un polygone (les stations situées dans un parc, ou hors d'une zone) est aussi rapide que dans DuckDB, que les points soient à l'intérieur ou à l'extérieur. Pour mettre en relation une couche entière de points avec une couche entière de polygones, employez [spatial.locate](super-sql/operators/geo_locate.md). |

### Voisins et grappes {#neighbours-and-clusters}

Cette famille couvre [spatial.knn](super-sql/operators/geo_knn.md), [spatial.dbscan](super-sql/operators/geo_dbscan.md)
et les [grappes](super-sql/operators/geo_cluster.md).

3 opérations. Contre PostGIS (2) : 3,49 s contre 5,89 s, rapport de 0,59, mémoire 10,45.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.knn`, 8 plus proches | 20 000 × 300 000 points | 2,15 | 1,68 | 1,47 | — | 2,96 | — | 0,57 | 883 / — / 886 / 87 |
| `spatial.knn_others`, 8 plus proches | 300 000 points | 2,38 | 1,81 | 1,54 | — | 2,92 | — | 0,62 | 910 / — / 922 / 86 |
| `spatial.dbscan`, 300 m, 5 points | 300 000 points | 3,74 | 2,51 | 2,44 | — | — | — | — | 2 266 / — / 2 208 / — |

</details>

| | |
|---|---|
| **Résultat** | Trouver les 8 plus proches parmi 300 000 points, pour 20 000 requêtes, prend 1,47 s sur 14 fils et 1,68 s sur 2, contre 2,96 s pour PostGIS avec son index GiST (rapport de 0,57 ; 0,62 pour `spatial.knn_others`). DuckDB n'a pas été comparé. |
| **Non comparée** | `spatial.dbscan`, qui mesure des distances géodésiques, alors que les autres systèmes mesurent des distances planaires. |
| **Mémoire** | Environ 0,9 Go en pointe, contre 90 Mo pour PostGIS ; 2,2 Go pour `spatial.dbscan`. |
| **Répartition du temps** | Il n'y a aucun index persistant : chaque requête construit ses candidats, et cette préparation est comptée dans le temps. PostGIS, lui, lit un index GiST construit d'avance (0,9 s pour toutes les couches, non compté). |
| **Pour les usages courants** | Trouver les stations les plus proches ou des grappes de restaurants prend de 1,5 à 2,5 s pour des centaines de milliers de points. Prévoyez de 1 à 2 Go de mémoire. |

### Mesures {#measures}

Cette famille couvre les [Mesures](super-sql/functions/st_measures.md), la [Géodésie](super-sql/functions/geo_geodesy.md),
[Distance sur la sphère et point le plus proche](super-sql/functions/st_closest.md),
[Comparer deux géométries](super-sql/functions/st_compare.md), [Azimut et projection](super-sql/functions/st_azimuth.md),
[spatial.areas](super-sql/operators/geo_area.md), les opérateurs de [Distances geo_*](super-sql/operators/geo_measures.md),
la [Rectangle englobant](super-sql/functions/st_bbox.md), ainsi que `spatial.x`, `spatial.y` et `spatial.npoints`, tirées des
[Accesseurs](super-sql/functions/st_accessors.md).

18 opérations. Contre DuckDB (9) : 1,52 s contre 3,45 s, rapport de 0,58, mémoire 2,25. Contre PostGIS (15) : 4,23 s contre 6,42 s, rapport de 0,69, mémoire 2,08.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.areas` (opérateur, géodésique) | 13 340 multipolygones | 0,96 | 0,73 | 0,39 | 0,84 | 0,605 | 0,46 | 1,21 | 698 / 122 / 374 / 87 |
| `spatial.area` | 13 340 multipolygones | 0,57 | 0,38 | 0,29 | 0,85 | 0,564 | 0,34 | 0,67 | 479 / 126 / 217 / 83 |
| `spatial.perimeter` | 13 340 multipolygones | 0,87 | 0,55 | 0,24 | 0,84 | 0,506 | 0,29 | 1,09 | 451 / 126 / 211 / 95 |
| `spatial.length` | 13 340 lignes | 0,55 | 0,36 | 0,20 | 0,49 | 0,337 | 0,41 | 1,07 | 305 / 101 / 125 / 81 |
| `spatial.npoints`, `spatial.numgeometries` | 13 340 multipolygones | 0,06 | 0,06 | 0,06 | 0,07 | 0,045 | 0,86 | 1,33 | 180 / 126 / 180 / 88 |
| `spatial.centroid` | 13 340 multipolygones | 0,16 | 0,12 | 0,09 | 0,09 | 0,055 | 1,00 | 2,18 | 339 / 126 / 202 / 81 |
| `spatial.envelope`, `spatial.xmin`, `spatial.ymax` | 13 340 multipolygones | 0,22 | 0,18 | 0,13 | — | — | — | — | 379 / — / 188 / — |
| `spatial.bbox` | 13 340 multipolygones | 0,13 | 0,10 | 0,08 | 0,11 | — | 0,73 | — | 287 / 130 / 189 / — |
| `spatial.point_on_surface` (opérateur) | 13 340 multipolygones | 0,30 | 0,21 | 0,14 | 0,09 | 0,067 | 1,56 | 3,13 | 379 / 152 / 211 / 75 |
| `spatial.x`, `spatial.y` | 1 M de points | 0,02 | 0,03 | 0,03 | 0,07 | 0,145 | 0,43 | 0,21 | 43 / 146 / 28 / 31 |
| `spatial.distance`, point × polygone | 50 000 paires point × polygone | 1,00 | 0,76 | 0,51 | — | — | — | — | 380 / — / 226 / — |
| `spatial.distancesphere`, point × point | 1 M de points | 0,13 | 0,13 | 0,13 | — | 0,195 | — | 0,67 | 36 / — / 31 / 61 |
| `spatial.distancesphere`, point × anneau | 50 000 paires point × ligne | 0,31 | 0,19 | 0,18 | — | 1,19 | — | 0,16 | 233 / — / 107 / 51 |
| `spatial.azimuth`, `spatial.project` | 1 M de points | 0,61 | 0,38 | 0,14 | — | 0,389 | — | 0,98 | 192 / — / 64 / 58 |
| `spatial.closestpoint` | 50 000 paires point × ligne | 0,74 | 0,43 | 0,44 | — | 0,891 | — | 0,48 | 351 / — / 160 / 41 |
| `spatial.shortestline` | 50 000 paires point × ligne | 0,74 | 0,45 | 0,57 | — | 0,867 | — | 0,52 | 432 / — / 178 / 50 |
| `spatial.maxdistance` | 50 000 paires point × polygone | 0,05 | 0,04 | 0,04 | — | 0,272 | — | 0,15 | 108 / — / 89 / 46 |
| `spatial.hausdorffdistance` | 1 334 paires de lignes | 0,18 | 0,17 | 0,20 | — | 0,295 | — | 0,58 | 138 / — / 137 / 36 |

</details>

| | |
|---|---|
| **Résultat** | Contre DuckDB sur 14 fils, SuperDB est en avance sur `spatial.area` (0,29 s contre 0,85 s), `spatial.perimeter` (0,24 s contre 0,84 s), `spatial.length`, `spatial.areas`, `spatial.bbox`, `spatial.npoints` et `spatial.x`, `spatial.y`, et en retard sur `spatial.point_on_surface`. Contre PostGIS sur 2 fils, il est en avance sur `spatial.area`, `spatial.x`, `spatial.y` et sur les distances (`spatial.closestpoint`, `spatial.shortestline`, `spatial.distancesphere`, `spatial.maxdistance`, `spatial.hausdorffdistance`), à égalité sur `spatial.areas`, `spatial.perimeter`, `spatial.length`, `spatial.npoints` et `spatial.azimuth`, en retard sur `spatial.centroid` et `spatial.point_on_surface`. |
| **En retard** | Contre PostGIS, `spatial.centroid` (2,2 fois son temps) et `spatial.point_on_surface` (3,1 fois ; 1,6 fois le temps de DuckDB). |
| **Coordonnées projetées** | Une géométrie dont une coordonnée dépasse 360 se mesure désormais dans le plan, dans l'unité de ses coordonnées, comme avec PostGIS sur `geometry`. La règle vaut pour les mesures, `spatial.azimuth`, `spatial.project`, le référencement linéaire, `spatial.segmentize`, et les opérateurs `spatial.areas`, `spatial.near_boxes` et `spatial.point_distance` (voir [Changements](changes.md#2026-12-25-stored-bounding-box-threads-generic-array-primitives-needs-the-experimental-engine)). Les couches de ce banc d'essai sont en longitude et en latitude : leurs réponses ne changent pas. |
| **Répartition du temps** | Dans le traitement de chaque position, écrit en SuperSQL, que le moteur évalue en passes fusionnées (voir [Moteur](#engine)). Les fils accélèrent le traitement d'une couche de nombreuses lignes (`spatial.perimeter` : 0,87 s sur 1 fil, 0,24 s sur 14 ; l'opérateur `spatial.areas` : 0,73 s sur 2 fils, 0,39 s sur 14). `spatial.point_on_surface` calcule chaque ligne avec une seule fonction : 0,21 s sur 2 fils. |
| **Pour les usages courants** | Calculer les superficies, les longueurs et les périmètres d'une couche entière de 13 340 multipolygones prend environ 0,25 s sur 14 fils, trois fois moins que DuckDB. Les distances entre un point et un anneau, les points les plus proches et les distances de Hausdorff se calculent plus vite que dans PostGIS. |

### Transformations {#transformations}

Cette famille couvre les [Projections](super-sql/functions/st_transform.md),
[Affinités, grille et découpage](super-sql/functions/st_affine.md), le
[Référencement linéaire](super-sql/functions/st_linear_referencing.md), les [Lignes](super-sql/functions/st_lines.md),
les [Enveloppes et formes englobantes](super-sql/functions/st_hulls.md), ainsi que `spatial.expand`, tirée de la
[Rectangle englobant](super-sql/functions/st_bbox.md).

14 opérations. Contre DuckDB (6) : 0,84 s contre 0,90 s, rapport de 1,00, mémoire 1,75. Contre PostGIS (8) : 1,89 s contre 3,23 s, rapport de 0,99, mémoire 2,21.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.transform` 4326 → 32198, points | 300 000 points | 0,04 | 0,04 | 0,04 | 0,09 | 0,069 | 0,44 | 0,58 | 39 / 104 / 31 / 87 |
| `spatial.transform` 4326 → 32198, polygones | 13 340 multipolygones | 0,25 | 0,22 | 0,18 | 0,42 | 0,167 | 0,43 | 1,32 | 528 / 210 / 433 / 108 |
| `spatial.translate` | 13 340 multipolygones | 0,22 | 0,20 | 0,23 | 0,11 | 0,061 | 2,09 | 3,28 | 461 / 189 / 336 / 93 |
| `spatial.rotate` | 13 340 multipolygones | 0,14 | 0,13 | 0,14 | 0,10 | 0,059 | 1,40 | 2,20 | 476 / 190 / 368 / 100 |
| `spatial.affine` | 13 340 multipolygones | 0,19 | 0,17 | 0,17 | 0,11 | 0,067 | 1,55 | 2,54 | 454 / 197 / 347 / 86 |
| `spatial.snaptogrid` 0,001 | 13 340 multipolygones | 1,09 | 0,84 | 0,72 | — | — | — | — | 614 / — / 420 / — |
| `spatial.expand` | 13 340 multipolygones | 0,10 | 0,08 | 0,08 | 0,07 | — | 1,14 | — | 283 / 129 / 183 / — |
| `spatial.clipbybox2d` | 13 340 multipolygones | 2,40 | 1,54 | 1,45 | — | — | — | — | 445 / — / 263 / — |
| `spatial.segmentize` 500 m | 1 334 multipolygones | 0,99 | 0,99 | 0,99 | — | — | — | — | 143 / — / 133 / — |
| `spatial.lineinterpolatepoint` | 13 340 lignes | 0,58 | 0,39 | 0,22 | — | 0,914 | — | 0,43 | 317 / — / 129 / 83 |
| `spatial.linesubstring` | 13 340 lignes | 0,65 | 0,46 | 0,28 | — | 1,22 | — | 0,38 | 359 / — / 178 / 84 |
| `spatial.linelocatepoint` | 50 000 paires point × ligne | 0,37 | 0,28 | 0,30 | — | 0,679 | — | 0,41 | 211 / — / 132 / 58 |
| `spatial.convexhull` | 1 334 multipolygones | 5,47 | 3,62 | 4,19 | — | — | — | — | 710 / — / 691 / — |
| `spatial.orientedenvelope`, `spatial.minimumboundingcircle` | 1 334 multipolygones | 11,62 | 7,40 | 8,60 | — | — | — | — | 966 / — / 780 / — |

</details>

| | |
|---|---|
| **Résultat** | `spatial.transform` devance DuckDB (0,18 s contre 0,42 s pour 13 340 multipolygones). Le référencement linéaire devance PostGIS (de 0,38 à 0,43 fois son temps). Les fonctions affines prennent de 1,4 à 2,1 fois le temps de DuckDB, et de 2,2 à 3,3 fois celui de PostGIS. |
| **Non comparées** | `spatial.snaptogrid`, `spatial.clipbybox2d`, `spatial.segmentize`, et les enveloppes (`spatial.convexhull` 5,5 s sur 1 fil et 3,6 s sur 2, `spatial.orientedenvelope` 11,6 s et 7,4 s, sur les 1 334 municipalités). |
| **Répartition du temps** | L'écriture de la sortie BSUP occupe une grande part du temps (voir ci-dessous). Le module d'écriture BSUP fait partie des travaux sur le moteur (voir [Travaux en cours](#work-in-progress)). |
| **Part de l'écriture BSUP** | Copier la seule sortie de la requête (la lire, l'écrire en BSUP, démarrer le processus) représente de 36 à 68 % du temps de `spatial.translate`, `spatial.rotate` et `spatial.affine` sur 14 fils, 25 % pour `spatial.transform` et 10 % pour `spatial.expand`, qui écrit peu. C'est une borne supérieure, car la copie inclut la lecture et le démarrage du processus. |
| **Pour les usages courants** | La reprojection d'une couche est plus rapide que dans DuckDB. Déplacer des points le long de 13 340 lignes prend de 0,2 à 0,3 s sur 14 fils. |

### Constructeurs et accesseurs {#constructors-and-accessors}

Cette famille couvre les [Accesseurs](super-sql/functions/st_accessors.md), les
[Constructeurs](super-sql/functions/st_constructors.md), les [Éditeurs](super-sql/functions/st_editors.md) et
[Collections et emprise](super-sql/functions/st_collections.md).

14 opérations. Contre DuckDB (13) : 1,45 s contre 1,20 s, rapport de 0,96, mémoire 0,89. Contre PostGIS (14) : 1,55 s contre 1,42 s, rapport de 1,18, mémoire 2,50.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.point`, `spatial.makepoint` (à partir de nombres) | 1 M de points | 0,03 | 0,02 | 0,02 | 0,08 | 0,246 | 0,25 | 0,08 | 62 / 274 / 32 / 39 |
| `spatial.makeenvelope` (à partir de nombres) | 1 M de points | 0,15 | 0,08 | 0,05 | 0,09 | 0,281 | 0,56 | 0,28 | 100 / 397 / 78 / 34 |
| `spatial.makeline`, point et point | 1 M de points | 0,10 | 0,06 | 0,05 | 0,08 | 0,167 | 0,62 | 0,36 | 62 / 270 / 49 / 42 |
| `spatial.collect_geom`, point et point | 1 M de points | 0,10 | 0,06 | 0,05 | 0,09 | 0,228 | 0,56 | 0,26 | 66 / 292 / 46 / 41 |
| `spatial.makepolygon`, `spatial.polygon` | 13 340 lignes | 0,20 | 0,20 | 0,21 | 0,09 | 0,064 | 2,33 | 3,12 | 399 / 181 / 388 / 64 |
| `spatial.collect_geom_array` par groupe | 13 340 multipolygones | 0,25 | 0,25 | 0,26 | 0,14 | 0,070 | 1,86 | 3,57 | 631 / 490 / 551 / 106 |
| `spatial.extent` par groupe | 13 340 multipolygones | 0,10 | 0,10 | 0,09 | 0,07 | 0,046 | 1,29 | 2,17 | 331 / 126 / 315 / 93 |
| `spatial.geometryn`, `spatial.exteriorring`, `spatial.numinteriorrings` | 13 340 multipolygones | 0,13 | 0,11 | 0,11 | 0,09 | 0,050 | 1,22 | 2,20 | 213 / 184 / 211 / 74 |
| `spatial.pointn`, `spatial.startpoint`, `spatial.endpoint` | 13 340 lignes | 0,03 | 0,03 | 0,03 | 0,07 | 0,033 | 0,43 | 0,91 | 112 / 101 / 112 / 76 |
| `spatial.reverse_geom` | 13 340 multipolygones | 0,17 | 0,17 | 0,16 | 0,12 | 0,057 | 1,33 | 2,98 | 356 / 209 / 355 / 88 |
| `spatial.flipcoordinates`, `spatial.force2d` | 13 340 multipolygones | 0,21 | 0,18 | 0,17 | 0,11 | 0,063 | 1,55 | 2,86 | 411 / 209 / 324 / 86 |
| `spatial.multi` | 13 340 lignes | 0,10 | 0,10 | 0,10 | 0,08 | 0,035 | 1,25 | 2,86 | 214 / 146 / 225 / 62 |
| `spatial.to_multipolygon` | 13 340 multipolygones | 0,16 | 0,15 | 0,15 | 0,09 | 0,045 | 1,67 | 3,33 | 302 / 186 / 302 / 100 |
| `spatial.geometrytype`, `spatial.dimension`, `spatial.srid` | 13 340 multipolygones | 0,04 | 0,04 | 0,04 | — | 0,036 | — | 1,11 | 149 / — / 149 / 73 |

</details>

| | |
|---|---|
| **Résultat** | SuperDB devance les deux autres pour construire des géométries à partir de nombres (1 million de points en 0,02 s, contre 0,08 s pour DuckDB et 0,25 s pour PostGIS ; enveloppes, lignes, collections de deux points), et devance DuckDB sur `spatial.pointn`. Il est en retard sur les fonctions qui écrivent une nouvelle géométrie à chaque ligne (`spatial.flipcoordinates`, `spatial.makepolygon` : de 1,6 à 3,1 fois le temps) et sur `spatial.collect_geom_array` par groupe. `spatial.extent` par groupe lit les rectangles englobants sans copier les positions : 0,10 s sur 2 fils, soit 1,3 fois le temps de DuckDB. |
| **Répartition du temps** | Surtout dans l'écriture de la sortie BSUP. L'analyse de la bibliothèque ne pèse plus comme coût fixe : 0,01 s pour `st.spq`, 0,03 s pour toute la bibliothèque (le moteur élague les déclarations inutilisées, voir [Moteur](#engine)) ; DuckDB, lui, met 0,05 s à démarrer et à charger `spatial`. |
| **Part de l'écriture BSUP** | Sur 14 fils, copier la seule sortie de la requête représente de 68 à 90 % du temps des fonctions qui écrivent des géométries (de 21 à 41 Mo de sortie : `spatial.reverse_geom`, `spatial.flipcoordinates`, `spatial.makepolygon`, `spatial.multi`…), et de 6 à 11 % de celui des fonctions qui écrivent peu (`spatial.extent`, `spatial.geometrytype`). C'est une borne supérieure, car la copie inclut la lecture et le démarrage du processus. |
| **Pour les usages courants** | Chaque accesseur répond en moins de 0,3 s sur 13 340 multipolygones. L'écart est rarement perceptible pour un utilisateur ; il se cumule toutefois dans les scripts qui lancent de nombreuses petites requêtes. |

### Superposition et construction {#overlay-and-build}

Cette famille couvre [geo_build](super-sql/multi-step/geo_build.md), [geo_overlay](super-sql/multi-step/geo_overlay.md),
[geo_buffer](super-sql/multi-step/geo_buffer.md), [geo_makevalid](super-sql/multi-step/geo_makevalid.md),
[geo_concavehull](super-sql/multi-step/geo_concavehull.md) et `geo-subdivide.sh`, tiré des [Lignes](super-sql/functions/st_lines.md).

9 opérations.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo-build.sh -polygons`, aller-retour | 114 polygones | 1,56 | 1,57 | 1,61 | — | — | — | — | 32 / — / 32 / — |
| `geo-build.sh -polygons`, aller-retour | 1 334 polygones | 5,52 | 5,41 | 5,40 | — | — | — | — | 222 / — / 223 / — |
| `geo-overlay.sh` intersection | 114 polygones × 476 cellules | 2,28 | 2,18 | 2,21 | — | — | — | — | 75 / — / 76 / — |
| `geo-overlay.sh` union | 114 polygones × 476 cellules | 1,57 | 1,52 | 1,62 | — | — | — | — | 75 / — / 76 / — |
| `geo-overlay.sh` intersection | 1 334 polygones × 432 cellules | 11,70 | 11,32 | 11,65 | — | — | — | — | 400 / — / 412 / — |
| `geo-buffer.sh` 200 m | 114 polygones | 3,15 | 2,93 | 3,10 | — | — | — | — | 179 / — / 181 / — |
| `geo-makevalid.sh` | 114 polygones | 1,99 | 2,03 | 1,97 | — | — | — | — | 69 / — / 70 / — |
| `geo-subdivide.sh` 64 | 114 polygones | 10,84 | 10,84 | 10,52 | — | — | — | — | 71 / — / 68 / — |
| `geo-concavehull.sh` 0,3 | 114 polygones | 18,99 | 16,72 | 16,71 | — | — | — | — | 212 / — / 185 / — |

</details>

| | |
|---|---|
| **Non comparées** | Dans DuckDB et PostGIS, GEOS refuse un polygone non valide des données (TopologyException), ou emploie un autre algorithme (zone tampon, réparation, subdivision, enveloppe concave). |
| **Répartition du temps** | Ces scripts de pilotage lancent plusieurs requêtes successives, chacune sur un seul fil : le temps reste le même sur 1, 2 et 14 fils. |
| **Pour les usages courants** | Superposer les 1 334 municipalités à une grille de 432 cellules prend 12 s. Pour une couche d'une centaine de polygones, prévoyez de 1,5 à 3 s pour une superposition, une zone tampon ou une réparation, 11 s pour une subdivision et 17 s pour une enveloppe concave. |

### Préparation et simplification {#preparation-and-simplification}

Cette famille couvre [spatial.validate](super-sql/operators/geo_validate.md) (avec `spatial.prepare_valid` et
`spatial.valid_pairs`) et [geo_simplify](super-sql/operators/geo_simplify.md) (la simplification d'une couverture).

6 opérations.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.prepare_valid`, `spatial.valid_pairs` | 1 334 multipolygones | 7,19 | 7,39 | 7,05 | — | — | — | — | 1 917 / — / 1 955 / — |
| `spatial.validate` | 1 334 multipolygones | 0,37 | 0,40 | 0,40 | — | — | — | — | 374 / — / 344 / — |
| `spatial.prepare_valid`, `spatial.valid_pairs` | 1 446 multipolygones | 9,24 | 9,34 | 9,04 | — | — | — | — | 1 263 / — / 1 255 / — |
| `spatial.validate` | 1 446 multipolygones | 0,27 | 0,27 | 0,27 | — | — | — | — | 261 / — / 265 / — |
| simplification de couverture (`dp-poly.sh`), 0,001° | 114 polygones | 1,37 | 1,38 | 1,37 | — | — | — | — | 42 / — / 42 / — |
| simplification de couverture (`dp-poly.sh`), 0,001° | 1 334 multipolygones | 4,99 | 4,75 | 4,79 | — | — | — | — | 213 / — / 204 / — |

</details>

| | |
|---|---|
| **Non comparées** | `spatial.validate` ne définit pas la validité comme `ST_IsValid`, et la simplification de couverture emploie un autre algorithme que celui des deux autres systèmes. |
| **Répartition du temps** | La préparation (`spatial.prepare_valid`, `spatial.valid_pairs`) occupe l'essentiel du temps et s'exécute sur un seul fil ; la vérification elle-même prend de 0,3 à 0,4 s. |
| **Pour les usages courants** | Vérifier les 1 334 municipalités prend 7 s et 2 Go de mémoire en pointe, une fois par couche. Les simplifier comme une couverture prend 5 s. |

### GeoJSON et GeoJSONSeq (lecture et écriture) {#geojson-and-geojsonseq-reading-and-writing}

Cette famille couvre [spatial.geomfromgeojson](super-sql/functions/st_constructors.md#spatialgeomfromgeojson) en entrée
et [spatial.asgeojson](super-sql/functions/st_output.md) en sortie, c'est-à-dire la conversion d'un texte GeoJSON contenu
dans un champ en géométrie, et inversement. Un *fichier* GeoJSON ou GeoJSONSeq, lui, est lu par le lecteur JSON de
SuperDB lui-même, sans analyseur écrit en SuperSQL (voir [GeoJSONSeq](super-sql/preparer/formats.md#geojsonseq)).
La lecture et l'écriture d'un fichier GeoJSONSeq entier seront mesurées plus tard (ligne
**GeoJSONSeq, fichier entier** ci-dessous).

2 opérations. Contre DuckDB (2) : 3,54 s contre 0,45 s, rapport de 5,82, mémoire 1,84. Contre PostGIS (2) : 3,91 s contre 0,92 s, rapport de 5,16, mémoire 4,72.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.asgeojson` | 13 340 multipolygones | 1,25 | 0,91 | 0,57 | 0,20 | 0,130 | 2,85 | 7,00 | 506 / 293 / 445 / 87 |
| `spatial.geomfromgeojson` | 13 340 textes GeoJSON | 2,97 | 3,00 | 2,97 | 0,25 | 0,790 | 11,88 | 3,80 | 435 / 223 / 435 / 100 |

</details>

| | |
|---|---|
| **Résultat** | SuperDB est en retard : `spatial.geomfromgeojson` prend 12 fois le temps de DuckDB et 4 fois celui de PostGIS ; `spatial.asgeojson`, 3 et 7 fois. |
| **Répartition du temps** | `spatial.geomfromgeojson` analyse le texte en SuperSQL, ligne par ligne, et ne tire aucun parti des fils (même temps sur 1, 2 et 14). Pour `spatial.asgeojson`, c'est la compression LZ4 de la sortie BSUP, chargée de longues chaînes, qui domine. |
| **Pour les usages courants** | Il est recommandé de lire une couche une seule fois depuis son fichier GeoJSONSeq, puis de l'enregistrer sous forme typée en BSUP (voir [Requêtes sur les géométries typées](super-sql/typed-geometries.md)) : les requêtes suivantes n'analysent plus jamais de texte. Écrire en texte GeoJSON une couche entière de 13 340 multipolygones prend 0,6 s, contre 0,2 s pour DuckDB. |
| **GeoJSONSeq, fichier entier** | à mesurer |

<a id="statistics"></a>
### Statistique spatiale {#spatial-statistics}

Cette famille couvre toutes les pages de [Statistique spatiale](super-sql/statistiques/intro.md). DuckDB et
PostGIS n'offrent aucun équivalent de ces opérateurs. Voici les temps de SuperDB pour 13 opérateurs, mesurés le
2026-12-26 sur les mêmes données que ci-dessus :

13 opérations.

<details>
<summary>Toutes les opérations de la famille</summary>

| Opération | Données | SuperDB 1 fil (s) | 2 fils (s) | 14 fils (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Pic en Mo : SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.weights_contig` queen, `spatial.weights_row` | 1 334 multipolygones | 0,14 | 0,14 | 0,14 | — | — | — | — | 167 / — / 167 / — |
| `spatial.weights_knn` 6, `spatial.weights_row` | 300 000 points | 1,47 | 1,10 | 0,85 | — | — | — | — | 802 / — / 764 / — |
| `spatial.moran` | 1 334 multipolygones | 0,06 | 0,05 | 0,05 | — | — | — | — | 42 / — / 38 / — |
| `spatial.lisa` | 1 334 multipolygones | 0,08 | 0,08 | 0,08 | — | — | — | — | 50 / — / 45 / — |
| `spatial.gi_star` | 1 334 multipolygones | 0,06 | 0,07 | 0,07 | — | — | — | — | 37 / — / 33 / — |
| `spatial.geary` | 1 334 multipolygones | 0,05 | 0,05 | 0,05 | — | — | — | — | 46 / — / 43 / — |
| `spatial.moran`, 6 plus proches | 300 000 points | 1,31 | 0,27 | 0,27 | — | — | — | — | 210 / — / 200 / — |
| `spatial.mean_center`, `spatial.std_ellipse` | 300 000 points | 0,42 | 0,40 | 0,40 | — | — | — | — | 213 / — / 211 / — |
| `spatial.kde_bandwidth` | 300 000 points | 0,27 | 0,28 | 0,28 | — | — | — | — | 155 / — / 155 / — |
| `spatial.hex_bin` 0,05 | 300 000 points | 0,50 | 0,38 | 0,28 | — | — | — | — | 358 / — / 405 / — |
| `spatial.square_grid` 0,01 | 114 polygones | 0,02 | 0,02 | 0,02 | — | — | — | — | 32 / — / 32 / — |
| `spatial.generatepoints` 20 | 1 334 multipolygones | 7,67 | 7,72 | 7,72 | — | — | — | — | 895 / — / 895 / — |
| `spatial.kest` | 300 000 points | 0,12 | 0,09 | 0,09 | — | — | — | — | 67 / — / 67 / — |

</details>

La comparaison avec R date du 2026-12-22 et emploie la version Rust de SuperDB de ce jour-là (R n'a pas été
relancé depuis). Elle porte sur les 1 334 municipalités et les 3 617 écoles publiques du Québec ; les
[bancs d'essai sur GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md)
donnent chaque mesure avec ses données.

| Famille | Temps | Comparaison avec R |
|---|---|---|
| Pondérations (contiguïté, plus proches voisins, distance) | de 0,3 à 0,8 s ; 5 s pour des bandes de 50 km | plus rapide que `poly2nb` (1 s) |
| Autocorrélation (Moran, LISA, Gi\*, Geary, comptage des jointures, Lee) | de 0,02 à 0,1 s ; de 0,3 à 0,8 s avec 999 permutations | aussi rapide ou plus rapide |
| Semis de points (centrographie, KDE, K de Ripley, test des quadrats) | de 0,1 à 3,2 s | non mesuré |
| Interpolation (IDW, variogramme, krigeage, spline) | de 0,14 à 4,6 s | gstat est de 2 à 50 fois plus rapide, sauf pour la validation croisée (0,9 s contre 20 s) |
| Modèles géographiquement pondérés (GWR, GWSS) | de 0,15 à 0,3 s | GWmodel : de 0,04 à 0,34 s |
| Points chauds émergents, 10 ans | 4 s | sfdep : 1,6 min |
| Risque relatif | 1 s ; 13 s pour la largeur de bande | spatstat est de 70 à 100 fois plus rapide |

La mémoire croît avec le nombre de paires de pondérations, à raison d'environ 360 octets par paire. La limite
pratique concerne donc les bandes de distance suffisamment larges pour attribuer des milliers de voisins à chaque
unité.

## Travaux en cours {#work-in-progress}

Les correctifs du moteur mesurés ici sont publics : ils forment la branche
[`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) de `gillesclement1/super`, dont
traite le signalement [superdb/super#7879](https://github.com/superdb/super/issues/7879). Nous avons proposé ses
corrections en amont, dans [superdb/super#7876](https://github.com/superdb/super/pull/7876) et
[superdb/super#7891](https://github.com/superdb/super/pull/7891). Le module d'écriture BSUP explique l'essentiel de l'écart
qui subsiste sur les constructeurs, les accesseurs et les transformations. Le cycle 11 était la dernière campagne ;
seule reste à venir la mesure d'un fichier GeoJSONSeq entier.

## Méthode {#method}

### Machine et moteurs {#machine-and-engines}

<a id="engine"></a>
| Élément | Réglage |
|---|---|
| Machine | un portable, Apple M4 Max, 14 cœurs (10 de performance, 4 d'efficacité), 36 Go de mémoire, macOS 27.3 |
| Charge | partagée avec d'autres travaux ; la charge moyenne, relevée à chaque exécution, a eu une médiane de 6,1 sur la campagne (2,8 au cycle 9, 5,3 au cycle 10) |
| SuperDB | `superdb/super` à `4d8853bce`, avec les correctifs 1 à 52 de la branche publique [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) (commit [`ec3c2faca`](https://github.com/gillesclement1/super/commit/ec3c2faca)), compilé avec `--release` : les corrections proposées dans [#7876](https://github.com/superdb/super/pull/7876) et [#7891](https://github.com/superdb/super/pull/7891) ; les travaux sur le moteur de [#7879](https://github.com/superdb/super/issues/7879) (`pack` et `unpack`, `map` avec arguments, `reduce`, `range`, `values` et `where` sur plusieurs fils, élagage par *zone map* à travers les fonctions de l'utilisateur, primitives génériques sur les tableaux, élagage des déclarations inutilisées de la bibliothèque, un module d'écriture BSUP qui encode les trames de colonnes sur plusieurs fils) ; puis 24, une fonction d'un seul argument évaluée une fois par valeur distincte ; 25, `search_sorted` ; 26, une lambda arithmétique évaluée en une seule passe ; 27, une correction du vérificateur de types ; 28, les portées dans la passe sémantique ; 29, `unnest` livre ses valeurs une tranche de lignes à la fois ; 30, la recherche de type sous le verrou de lecture ; 31, les valeurs du mémo d'une fonction évaluées sur plusieurs fils ; 32, `unnest` ne découpe que les longues sorties ; 33, une fonction récursive n'est pas répartie pour son mémo ; 34, une récursion est répartie à raison d'un morceau par fil ; 35, l'optimiseur ne remonte plus un filtre au-delà d'un `values` qui calcule son champ avec une fonction, si bien que ce champ n'est plus calculé deux fois ; 36, une lambda fusionnée peut rendre un tableau de longueur fixe ; 37, un indice littéral est lu une seule fois ; 38, les morceaux de la fonction de `map` sont réassemblés sans constructeur ; 39, un nombre converti vers son propre type reste lui-même ; 40, `sum` additionne chaque suite d'un groupe dans une variable locale ; 41, une lambda fusionnée peut rendre un enregistrement à champs fixes ; 42, les fonctions mathématiques lisent un vecteur de `float64` comme une tranche ; 43, analyse statique et mise en forme, sans changement de comportement ; 44, une lambda fusionnée appelle les fonctions mathématiques (`sin`, `cos`, `atan2`, `pow`…) et compare un chemin à une chaîne ; 45, une lambda fusionnée parcourt les enregistrements, les tableaux et une récursion bornée par un littéral ; 46, une conditionnelle fusionnée calcule chaque branche coûteuse sur les éléments qui la prennent ; 47, `[unnest e | sort this]` trie chaque tableau comme un vecteur ; 48, un tri sur une seule clé numérique trie par les préfixes seuls ; 49, une fonction récursive est évaluée une fois par entier distinct ; 50, des tests seulement ; 51, `values` et `where` sur plusieurs fils fusionnent les vecteurs d'un même type d'une valeur dynamique ; 52, l'optimiseur garde un `values` qui appelle une fonction devant un agrégat. Le nombre de fils se règle avec la variable d'environnement `SUPER_THREADS` (1, 2, ou 0 pour un par cœur). |
| Fils de SuperDB | `SUPER_THREADS` : 1, 2 (le réglage d'un petit serveur de production), et 0, un par cœur (14) |
| Extension | la bibliothèque de `main` à [`2e42873`](https://github.com/gillesclement1/superdb-spatial-extension/commit/2e42873), la même pendant toute la campagne |
| DuckDB | CLI 2.0.1, version officielle macOS arm64, extension `spatial` ; réglages par défaut (14 fils, limite de mémoire de 80 %), plus `geometry_always_xy = true` |
| PostGIS | PostgreSQL 19.0, PostGIS 3.7.0 (GEOS 3.15.1, PROJ 9.9.0), image arm64 native construite comme `postgis/postgis`, dans un conteneur Docker limité à 14 processeurs et 6 Go ; les réglages de l'image (`max_parallel_workers_per_gather` 2, `shared_buffers` 128 MB, `work_mem` 4 MB, `jit` désactivé) ; index GiST sur les couches des jointures et des plus proches voisins |
| Rectangle englobant enregistré | non utilisé |
| Tours | 3 exécutions de chaque opération sur chaque système, dont on retient la médiane ; DuckDB et PostGIS d'abord, en alternance, puis SuperDB |

### Ce que mesure chaque comparaison {#what-each-comparison-measures}

| | SuperDB | DuckDB | PostGIS |
|---|---|---|---|
| Opération | la fonction ou l'opérateur de l'extension | la fonction `ST_*` équivalente | la fonction `ST_*` équivalente |
| Données | les couches ci-dessous, typées, dans des fichiers BSUP | les mêmes couches, exportées avec des géométries natives, dans des tables | les mêmes couches, dans des tables `geometry(4326)`, avec des copies `geography` |
| Ressources | 14 fils contre DuckDB ; 2 fils contre PostGIS | 14 fils | au plus 2 processus parallèles et le processus meneur |
| Temps mesuré | le processus `super` entier : démarrage, analyse de la bibliothèque, lecture de l'entrée BSUP, la requête, écriture de la sortie BSUP ; pour les opérateurs qui demandent une préparation (`spatial.relate`, `spatial.knn`…), la préparation aussi | le processus CLI entier, démarrage et `LOAD spatial` compris (0,05 s), sortie écrite en Parquet | l'instruction seule (`\timing` de `COPY (query) TO` un fichier binaire du serveur) : connexion, démarrage et lecture à froid du disque exclus |
| Mémoire | mémoire résidente de pointe du processus | mémoire résidente de pointe du processus | pointe du processus serveur et de ses processus parallèles, échantillonnée toutes les 10 ms |

Le temps mesuré avantage PostGIS : son instruction s'exécute sur des données déjà en mémoire partagée, alors que
SuperDB et DuckDB démarrent un processus et lisent un fichier. Le chargement des couches n'est chronométré pour
aucun système.

**Mêmes réponses.** Le 2026-12-24, nous avons relu chaque sortie de DuckDB et de PostGIS et l'avons comparée, ligne
par ligne, à celle de SuperDB : positions à 1e-9 degré près (1e-8 pour les fonctions géodésiques, 1e-6 m après
`spatial.transform`), nombres à 1e-12 près en valeur relative (1e-6 pour les mesures géodésiques), textes identiques.
Il suffit qu'une seule ligne diffère pour que l'opération soit exclue de la comparaison. Le 2026-12-26, SuperDB
donne les mêmes réponses sur 1, 2 et 14 fils, et les mêmes réponses que la version 2.0 sur chaque opération
comparée. Sept scripts de pilotage (construction, superposition, zone tampon, réparation, subdivision) s'écartent de la
2.0 sur 1 à 27 lignes, dans la structure du résultat ; ils demeurent exclus de la comparaison avec les autres
systèmes.

**Distinction entre écriture et calcul.** Pour les 14 opérations dont le résultat est une géométrie (constructeurs et
transformations), les lignes **Part de l'écriture BSUP** comparent la requête à une commande `super -f bsup` qui se
borne à copier son fichier de sortie (même taille, aucun calcul), sur 14 et sur 2 fils ; la différence donne une
approximation du temps de calcul. Les autres familles écrivent un nombre ou un booléen par ligne : leur temps
d'écriture est négligeable.

**Rapports.** Pour chaque famille, le rapport est la moyenne géométrique, sur les opérations que les deux systèmes ont
exécutées avec les mêmes réponses, du temps de SuperDB sur 14 fils ÷ celui de DuckDB, et du temps de SuperDB sur
2 fils ÷ celui de PostGIS.

**Historique distinct.** La comparaison de SuperDB avec lui-même (1.x, 2.0, cycles successifs) figure au
[journal](#log) et dans les
[bancs d'essai sur GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md).
Les rapports à DuckDB et à PostGIS ne sont jamais reportés d'une campagne à l'autre : chaque fois, les trois
systèmes sont mesurés de nouveau dans la même fenêtre.

| Campagne | Moteur | Charge médiane |
|---|---|---|
| cycle 9 | [`4474cbc51`](https://github.com/gillesclement1/super/commit/4474cbc51), correctifs 1 à 47 | 2,8 |
| cycle 10 | [`76bab2344`](https://github.com/gillesclement1/super/commit/76bab2344), correctifs 1 à 50 | 5,3 |
| cycle 11 | [`ec3c2faca`](https://github.com/gillesclement1/super/commit/ec3c2faca), correctifs 1 à 52 | 6,1 |

### Données {#data}

| Données | Lignes |
|---|---|
| Municipalités du Québec | 1 334 multipolygones ; dix fois, 13 340 multipolygones, 3,1 millions de positions |
| Leurs anneaux extérieurs | 1 334 ou 13 340 lignes ; 1 334 paires d'anneaux consécutifs |
| Points sur le Québec | 1 million, 300 000, et 20 000 requêtes pour les plus proches voisins |
| Paires point × polygone et point × ligne | 50 000, chaque point apparié à une municipalité par un code |
| Une seconde couche de polygones | 1 446 multipolygones, et 31 688 multilignes, contre les 1 334 municipalités |
| Superposition et construction | 114 polygones avec une grille de 476 cellules ; 1 334 polygones avec une grille de 432 cellules |
| Textes GeoJSON | 13 340 textes GeoJSON |

<a id="update"></a>
## Tenir cette page à jour {#keeping-this-page-up-to-date}

Le cycle 11 est la dernière campagne. Si vous mesurez de nouveau les systèmes, suivez la méthode ci-dessus,
remplacez les deux tableaux de synthèse et les tableaux repliés, mettez à jour les lignes **Résultat** (n'écrivez
une cause que si elle est mesurée), ajoutez une ligne au [journal](#log), et conservez les ancres vers lesquelles
pointe le livre (`#joins-and-relations`, `#predicates`, `#neighbours-and-clusters`, `#measures`, `#transformations`,
`#constructors-and-accessors`, `#geojson-and-geojsonseq-reading-and-writing`, `#statistics`). La lecture et
l'écriture des formats autres que GeoJSON et GeoJSONSeq restent hors de la comparaison. L'échelle et ses couleurs
reprennent celles de la [synthèse](#summary-by-family) (classes dans `theme/benchmarks.css`).

## Journal {#log}

| Date | Changement |
|---|---|
| 2026-12-26 | Fin du cycle 11, la dernière campagne : moteur `spatial-engine` avec les correctifs 1 à 52 (`ec3c2faca`), bibliothèque `2e42873` ; les trois systèmes mesurés le même jour sous une charge médiane de 6,1. Contre DuckDB 0,84 (37 opérations comparées, en avance), contre PostGIS 0,94 (50, à égalité). Voisins et grappes de 0,98 à 0,59 contre PostGIS ; mesures de 0,65 à 0,58 contre DuckDB ; prédicats de 0,69 à 0,61. Nouvelle section Méthode, par comparaison. Les chiffres des cycles précédents cités dans les familles ne figurent plus que dans ce journal. |
| 2026-12-26 | Lecture et écriture des formats autres que GeoJSON et GeoJSONSeq retirées de la comparaison (convertissez-les avec `ogr2ogr`) ; les familles Lecture des formats et Écriture des formats sont remplacées par GeoJSON et GeoJSONSeq (2 opérations), et les totaux sont recalculés sans les autres : 92 opérations mesurées, 37 comparées avec DuckDB (rapport de 0,90), 50 avec PostGIS (1,01). |
| 2026-12-26 | Fin du cycle 9 : moteur `spatial-engine` avec les correctifs 1 à 47 (`4474cbc51`), bibliothèque `main` (`6f7119a`, `spatial.areas` par `map` en une seule passe fusionnée) ; DuckDB et PostGIS mesurés de nouveau juste avant SuperDB, même jour, même machine. Mesures à 0,65 contre DuckDB et 0,73 contre PostGIS (`spatial.area` de 0,67 s à 0,54 s sur 1 fil). Le temps de `spatial.azimuth` est bimodal d'une exécution à l'autre : 0,14 ou 0,56 s sur 14 fils, avec le moteur du cycle 8 comme avec celui-ci ; ses 0,58 s dans cette campagne ne sont donc pas une régression. |
| 2026-12-26 | Fin du cycle 8 : moteur `spatial-engine` avec les correctifs 1 à 42 (`49fde1b4a`), bibliothèque `main` (`655ea4f`) ; DuckDB et PostGIS mesurés de nouveau juste avant SuperDB, même jour, même machine. Les rapports à PostGIS de cette ligne viennent de cette nouvelle mesure de PostGIS : les constructeurs et accesseurs passent de 1,18 à 1,26 bien que SuperDB n'ait pas ralenti (une exécution A/B des correctifs 35 et 42 concorde à 1 ms près). Mesures en avance sur les deux (0,67 contre DuckDB, 0,72 contre PostGIS) avec les correctifs 36 à 42. |
| 2026-12-26 | Fin du cycle 7 : moteur `spatial-engine` avec les correctifs 1 à 35 (`08adb69da`), bibliothèque `main` (`1778d8a`) ; DuckDB et PostGIS : les temps du même jour que la ligne ci-dessous. `spatial.point_on_surface` calcule chaque ligne avec une seule fonction (de 0,55 s à 0,24 s sur 2 fils, sans limite de 4 096 croisements par polygone) ; `spatial.extent` lit les rectangles englobants avec `spatial._gt_box` (de 0,18 s à 0,10 s) ; le correctif 34 corrige `spatial.extent` sous le correctif 33 ; le correctif 35 empêche qu'un champ calculé par une fonction soit calculé deux fois. |
| 2026-12-26 | Fin du cycle 6 : SuperDB, DuckDB et PostGIS mesurés le même jour, sur la même machine ; moteur `spatial-engine` avec les correctifs 1 à 33 (`0ab5c91ee`), bibliothèque `main` (`6010b8c`). Le correctif 32 corrige le recul des plus proches voisins (rapport de 1,07 contre PostGIS) ; le correctif 33 corrige l'opérateur `spatial.areas` sur 14 fils ; la règle planaire au-delà de 360 couvre désormais les directions, le référencement linéaire, `spatial.segmentize` et les opérateurs de mesure. |
| 2026-12-26 | Mise à jour intermédiaire, SuperDB seulement : moteur `spatial-engine` avec les correctifs 1 à 31 (`4abd2a244`), bibliothèque `main` (`31a3655`) ; DuckDB et PostGIS encore du 2026-12-24, à mesurer de nouveau le même jour à la fin du cycle. Prédicats en avance sur DuckDB ; un recul sur les plus proches voisins (correctif 29, corrigé par le correctif 32 après la campagne) ; mesures sur les coordonnées projetées désormais planaires. |
| 2026-12-25 | SuperDB mesuré de nouveau : moteur avec les 27 correctifs de `spatial-engine` (`a2e40ec2f`), bibliothèque `main` (`891f060`) ; DuckDB et PostGIS du 2026-12-24. Nouvelle famille Préparation et simplification ; temps de SuperDB pour 13 opérateurs de statistique ; part de l'écriture BSUP pour les constructeurs, les accesseurs et les transformations. |
| 2026-12-25 | La couleur jaune couvre désormais les rapports de 0,9 à 1,5 (proches) ; le rouge commence au-dessus de 1,5. |
| 2026-12-25 | Couleurs sur les temps de SuperDB des tableaux de synthèse. Anciennes mesures isolées retirées : leurs chiffres sont maintenant sur les pages des fonctions, ou remplacés par les familles. |
| 2026-12-25 | Page refaite par famille, contre DuckDB et PostGIS (campagne du 2026-12-24 : moteur `4d8853bce` + 20 correctifs, bibliothèque `161e1d0`). |
| 2026-12-23 | Version 2.0 contre 1.x, et une première comparaison avec DuckDB et PostGIS (moteur `4d8853b`, bibliothèque 2.0.0). |
| 2026-12-22 | Statistique spatiale contre R. |
