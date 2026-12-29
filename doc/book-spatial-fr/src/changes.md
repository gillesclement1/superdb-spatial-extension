# Changements {#changes}

Cette page résume ce qu'apporte chaque version. Pour le détail de chaque changement (mesures, cas limites, méthode
de vérification), consultez le [journal des changements sur GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/CHANGELOG.md).
La 2.0.0 est la seule version numérotée ; les autres changements portent la date du commit qui les a intégrés à
`main`.

Les entrées antérieures à la 3.0 gardent les noms de leur époque (`st_area`, `geo_knn`, …) ; leurs noms en 3.0
figurent à la page [Les deux packages](getting-started/packages.md#from-2x-names-to-30-names).

Chaque entrée regroupe ses éléments sous les intertitres suivants, selon le cas :
- **Nouveau** : fonctions, opérateurs et pages ;
- **Modifié** : les changements perceptibles par une requête existante (une sortie différente, une erreur là où un
  résultat était obtenu) ; un script ou un test peut alors devoir être mis à jour ;
- **Amélioré** : les mêmes résultats, obtenus plus vite ou avec moins de mémoire ;
- **Corrigé** : des résultats erronés, désormais exacts ; ceux qui étaient produits sans erreur figurent aussi dans
  le tableau ci-dessous ;
- **Limites** : ce qui, à notre connaissance, ne fonctionne pas encore.

## 3.0.0 (prototype), 2026-12-29 : deux packages, `spatial` et `postgis` {#300-prototype-2026-12-29-two-packages-spatial-and-postgis}

Un prototype, sur la branche `package`, pour SuperDB avec les packages
([superdb/super#7807](https://github.com/superdb/super/pull/7807), pas encore fusionnée) ; `main` reste en 2.x.

**Modifié**
- La bibliothèque devient un package SuperSQL, `spatial` : une requête la charge avec `import spatial`, et non plus avec
  une liste de fichiers `-I`, et nomme ses membres `spatial.area`, `spatial.knn`, `spatial.Point`, … sans les préfixes
  `st_`, `geo_`, `geo9_` et `GEO_`. Chaque nom de la 2.x en reçoit un nouveau, que donne la page
  [Les deux packages](getting-started/packages.md#from-2x-names-to-30-names) ; 24 font exception à la règle
  (`geo_area` devient `spatial.areas`, `geo9_intersects` devient `spatial.im_intersects`, …).
- Les types sont nommés par le package dans les résultats : `spatial.Point`, `<"spatial.Point">`. La 3.0 ne reconnaît
  pas comme tels les couches typées stockées par la 2.x.
- Les tables `geo_contacts` et `geo9_contacts` deviennent `contacts` et `de9im_contacts`.
- Les messages d'erreur nomment la fonction par son nom de la 3.0 (`spatial.typed: …`).

**Nouveau**
- Le package `postgis` (dossier `postgis/`) : les 114 noms PostGIS de la 2.x (`st_area`, `st_contains`, …) par-dessus
  `spatial`, pour garder les habitudes de PostGIS et migrer pas à pas.
- Un package a sa propre portée : une constante déclarée par une requête ne masque plus un champ de la bibliothèque ;
  la règle « déclarez vos propres constantes entre parenthèses » n'a plus lieu d'être avec `import`.
- Les pages [Installation](getting-started/install.md), pour SuperDB avec les packages, et
  [Les deux packages](getting-started/packages.md).

**Limites**
- Le moteur Go de la demande s'arrête sur les types nommés des géométries, et la bibliothèque a besoin de fonctions du
  moteur Rust expérimental, qui n'a pas encore d'imports : l'essentiel de la bibliothèque ne pourra s'exécuter par
  `import` qu'à ce moment-là. Les exemples de ce livre s'exécutent sur le moteur Rust au moyen d'un émulateur d'`import`.
- Les figures du livre montrent encore les noms de la 2.x.

## Résultats à recalculer {#results-to-compute-again}

Ces défauts produisaient des résultats erronés **sans erreur**. Recalculez tout résultat obtenu avant le correctif dans
la situation décrite à la deuxième colonne ; les autres résultats demeurent valides.

| Résultats | Erronés lorsque | Corrigé dans `main` | Versions concernées |
|---|---|---|---|
| `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`, `st_disjoint` d'un point et d'un polygone | le polygone est en coordonnées projetées (mètres) | [`842c884`](https://github.com/gillesclement1/superdb-spatial-extension/commit/842c884), 2026-12-25 | 2.0.0 et antérieures |
| `st_area`, `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin`, `st_distancesphere`, `st_closestpoint`, `st_shortestline` | la géométrie est en coordonnées projetées | [`31a3655`](https://github.com/gillesclement1/superdb-spatial-extension/commit/31a3655), 2026-12-25 | 2.0.0 et antérieures |
| `st_azimuth`, `st_project`, `st_lineinterpolatepoint`, `st_linesubstring`, `st_linelocatepoint`, `st_segmentize`, et les opérateurs `geo_area`, `geo_near_boxes`, `geo_point_distance` | la géométrie est en coordonnées projetées | [`6010b8c`](https://github.com/gillesclement1/superdb-spatial-extension/commit/6010b8c), 2026-12-26 | 2.0.0 et antérieures |
| [st_makepolygon](super-sql/functions/st_constructors.md#spatialmakepolygon), ainsi que la superficie, la longueur ou les tests calculés sur le polygone obtenu | la ligne n'est pas fermée, ou compte moins de quatre positions ; c'est désormais une erreur | [`216a808`](https://github.com/gillesclement1/superdb-spatial-extension/commit/216a808), 2026-12-26 | 2.0.0 et antérieures |
| [geo_knn, geo_knn_others](super-sql/operators/geo_knn.md), [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md), [geo_voronoi, geo_delaunay](super-sql/operators/geo_voronoi.md), ainsi que toute statistique calculée à partir de leurs voisins | les points sont en coordonnées projetées ; c'est désormais une erreur | [`216a808`](https://github.com/gillesclement1/superdb-spatial-extension/commit/216a808), 2026-12-26 | 2.0.0 et antérieures |
| [geo_locate](super-sql/operators/geo_locate.md), [geo_validate](super-sql/operators/geo_validate.md), [geo_intersection_area, geo_area_shares](super-sql/operators/geo_intersection_area.md), [geo_relate](super-sql/operators/geo_relate.md) et les autres opérateurs qui lisent les tables de `geo_prepare`, `geo_prepare_locate`, `geo_prepare_valid`, `geo_prepare_area` ou `geo_prepare_lines` | les polygones ou les lignes ont été préparés en coordonnées projetées ; c'est désormais une erreur | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| `geo_intersection_area`, `geo_area_shares` | `geo_prepare_area` a préparé plusieurs couches dans une même requête (un anneau pouvait prendre l'orientation de l'anneau d'une autre couche) | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| [st_geomfromtext, st_geomfromewkt](super-sql/functions/st_formats.md#spatialgeomfromtext), [st_geomfromwkb, st_geomfromewkb](super-sql/functions/st_binary.md#spatialgeomfromwkb-spatialgeomfromewkb), ainsi que la superficie, la longueur ou les tests calculés sur ce qu'elles lisent | un anneau n'est pas fermé, ou compte moins de quatre positions ; c'est désormais une erreur | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| toute fonction de la bibliothèque | la requête déclare, à son niveau supérieur, une constante qui porte le nom d'un champ employé par la bibliothèque (`const b = …`) ; déclarez vos constantes entre parenthèses ([Installation](getting-started/install.md#the-library)) | remède documenté dans [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| `st_intersects`, `st_covers`, `st_disjoint` d'un point et d'un polygone | le polygone est en coordonnées projetées et porte un rectangle englobant enregistré (`st_addbbox`), et le point se trouve à moins d'un centimètre à l'extérieur de ce rectangle | [`6b265b8`](https://github.com/gillesclement1/superdb-spatial-extension/commit/6b265b8), 2026-12-26 | `main` depuis le 2026-12-25 (`842c884`), et non la 2.0.0 |
| `geo_intersection_area`, `geo_area_shares` | les parties d'un MultiPolygon ont une arête commune (superficies plusieurs fois trop grandes), ou se chevauchent, ou un polygone traverse l'antiméridien ; le résultat est désormais juste pour les arêtes communes, et les deux autres cas donnent une erreur | [`c2586ef`](https://github.com/gillesclement1/superdb-spatial-extension/commit/c2586ef), 2026-12-23 | antérieures à la 2.0.0 |
| les opérateurs qui lisent des jeux de données préparés (pondérations, index spatial, plus proches voisins) | exécutés sous `super -c` dans un dossier qui contient des fichiers portant le nom des tables | [`d7c1e6a`](https://github.com/gillesclement1/superdb-spatial-extension/commit/d7c1e6a), 2026-12-23 | antérieures à la 2.0.0 |
| [geo_weights_row](super-sql/operators/geo_weights.md), ainsi que toute statistique calculée à partir de ses pondérations | les pondérations sont des entiers (elles valaient 0 en sortie) | [`3ac5f9e`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3ac5f9e), 2026-12-22 | statistique spatiale, lot 1, antérieures à la 2.0.0 |

## 2026-12-26 : des résultats erronés produits sans erreur, désormais signalés par une erreur {#2026-12-26-wrong-results-without-an-error-now-errors}

**Corrigé**
- [st_makepolygon](super-sql/functions/st_constructors.md#spatialmakepolygon), appliquée à une ligne non fermée ou de
  moins de quatre positions, produisait un polygone, et `st_area` en calculait sans erreur une superficie erronée (un
  triangle de 42,4 km² privé de sa dernière position mesurait 25 745 km²). Elle renvoie désormais l'erreur de
  `st_polygon`, comme PostGIS.
- Les lecteurs de WKT et de WKB, [st_geomfromtext et st_geomfromewkt](super-sql/functions/st_formats.md#spatialgeomfromtext),
  [st_geomfromwkb et st_geomfromewkb](super-sql/functions/st_binary.md#spatialgeomfromwkb-spatialgeomfromewkb), refusent
  désormais un anneau non fermé ou de moins de quatre positions, avec une erreur qui nomme la fonction, comme
  PostGIS. `st_geomfromgeojson` accepte encore un tel anneau sans le modifier, à l'image de `ST_GeomFromGeoJSON` dans PostGIS :
  vérifiez donc vos couches avec [geo_validate](super-sql/operators/geo_validate.md).
- [geo_prepare_knn, geo_knn, geo_knn_others](super-sql/operators/geo_knn.md),
  [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md),
  [geo_voronoi et geo_delaunay](super-sql/operators/geo_voronoi.md) interprétaient des coordonnées projetées (des
  mètres, comme en EPSG:32198) comme des degrés. Ils produisaient ainsi, sans erreur, des voisins, des distances, des
  grappes et des cellules erronés. Désormais, un point dont la `lon` est hors de l'intervalle [-180, 180] ou la `lat`
  hors de [-90, 90] provoque une erreur qui désigne sa ligne, comme dans les opérateurs de statistique ;
  `geo_prepare_knn` l'exclut des tables.
  Convertissez d'abord une couche projetée avec `st_transform`. En longitude et en latitude, les réponses restent
  les mêmes.
- Les autres opérateurs préparés interprétaient eux aussi, sans erreur, des coordonnées projetées comme des degrés :
  [geo_locate](super-sql/operators/geo_locate.md) ne trouvait aucun polygone pour un point situé à l'intérieur de
  l'un d'eux, [geo_validate](super-sql/operators/geo_validate.md) situait le trou d'un carré de 100 km hors de son
  anneau extérieur, et [geo_intersection_area](super-sql/operators/geo_intersection_area.md) ne trouvait aucune
  intersection. `geo_prepare`, `geo_prepare_locate`, `geo_prepare_valid`, `geo_prepare_area` et `geo_prepare_lines`
  refusent désormais tout polygone ou toute ligne dont une position est hors de [-180, 180] × [-90, 90] : ils
  l'excluent des tables et produisent une erreur qui le désigne.
- Appelé sur plusieurs couches dans une même requête, `geo_prepare_area` pouvait orienter un anneau d'après les
  anneaux de même numéro des autres couches, et produire une erreur ou une superficie erronée. Il oriente désormais
  chaque couche séparément.
- `geo_knn` et `geo_knn_others` interrompaient la requête lorsque N valait 0 ; ils renvoient désormais l'erreur sur N.
- Une constante déclarée au début d'une requête (`const b = 1`) masquait le champ de même nom dans la bibliothèque,
  qui partage la portée de la requête : `st_contains` pouvait alors donner une réponse erronée. Déclarez vos
  constantes entre parenthèses (voir [Installation](getting-started/install.md#the-library)).
- Avec un [rectangle englobant enregistré](super-sql/functions/st_bbox.md#the-stored-bounding-box) sur un polygone
  en coordonnées projetées, le test du rectangle arrondissait le point et le rectangle sur la grille de 1e-7, alors
  que le test exact des coordonnées projetées opère au centimètre. Un point situé à moins d'un centimètre à
  l'extérieur du rectangle était donc considéré comme extérieur par le test du rectangle, mais comme situé sur la
  frontière par le test exact : `st_intersects`, `st_covers` et `st_disjoint` répondaient différemment selon la
  présence de `st_addbbox`. Le test du rectangle emploie désormais la grille du test exact. Le cas de validation (un
  carré projeté et sept points alentour) présentait 3 écarts ; il n'en présente plus aucun. Commit `6b265b8`.

## 2026-12-25 : rectangle englobant enregistré, fils d'exécution, primitives génériques de tableaux (exige le moteur expérimental) {#2026-12-25-stored-bounding-box-threads-generic-array-primitives-needs-the-experimental-engine}

Il ne s'agit pas d'une version : la bibliothèque sur `main` exige le moteur expérimental, soit `superdb/super` à
`4d8853bce` avec les correctifs de la branche `spatial-engine` (voir [Installation](getting-started/install.md)).

**Nouveau**
- [st_addbbox, st_dropbbox et st_hasbbox](super-sql/functions/st_bbox.md#spatialaddbbox) enregistrent, retirent et
  détectent le membre `bbox` du GeoJSON (RFC 7946, section 5).
- Quand une bbox est enregistrée, `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`,
  `st_disjoint` et `st_dwithin` écartent sans calcul exact tout point situé hors du rectangle, et les fonctions de
  `st_xmin` à `st_expand` lisent directement le rectangle (voir [Le rectangle englobant enregistré](super-sql/functions/st_bbox.md#the-stored-bounding-box)).
- [L'indexation spatiale à la manière de l'ADM](spatial-indexing.md) : ce que permettent aujourd'hui le
  rectangle englobant enregistré, une couche triée et les zone maps, et ce qui reste à faire.

**Modifié**
- **Les mêmes réponses, erreurs comprises**, avec ou sans bbox enregistrée (`validation/bbox/validate.sh`).
- **Le rectangle englobant fait foi** : une bbox qui ne contient pas sa géométrie produit des réponses erronées. Recalculez-la avec
  `st_addbbox` après toute modification des coordonnées, ou retirez-la avec `st_dropbbox`.
- **geo_knn, geo_knn_others et geo_dbscan renvoient leurs lignes triées** (par `pid`, puis par `rang`), quel que soit
  le nombre de fils d'exécution.
- **Les mesures, les prédicats de point dans un polygone, le WKB et les transformations affines exigent le moteur
  expérimental** : sur une compilation officielle, une requête qui les appelle s'interrompt sur l'erreur `no such function`.

**Amélioré** : avec `SUPER_THREADS=2`, les tests de point dans un polygone, les superficies, les longueurs et
`st_dwithin` s'exécutent de 1,4 à 1,7 fois plus vite, pour un temps processeur à peu près égal. Avec une bbox
enregistrée, la comparaison de 50 000 points au rectangle englobant de Montréal prend 0,03 s au lieu de 2,15 s (voir
[Bancs d'essai](benchmarks.md#summary-by-family)).

`geo_point_on_surface` calcule désormais chaque géométrie par une fonction appliquée à sa ligne, et non plus par des
jointures ; les lignes se répartissent donc entre les fils d'exécution. Sur 13 340 multipolygones, il prend 0,25 s au
lieu de 0,55 s sur 2 fils, et 0,15 s au lieu de 0,51 s sur 14, avec les mêmes points. La limite de 4 096 traversées
de la ligne de balayage par polygone disparaît.

`st_extent`, les fonctions de `st_xmin` à `st_ymax`, `st_envelope` et `st_expand` obtiennent le rectangle englobant de
chaque géométrie sans recopier ses positions dans un seul tableau : sur 98 groupes de multipolygones, `st_extent` prend
0,10 s au lieu de 0,14 s sur 2 fils, avec les mêmes rectangles englobants.

`st_affine`, `st_translate`, `st_scale`, `st_rotate` et `st_rotate_origin` déplacent chaque position par une fonction
purement arithmétique, que le moteur du 2026-12-26 évalue en une seule passe. Sur 13 340 multipolygones avec 2 fils,
`st_affine` prend 0,16 s au lieu de 0,20 s, et `st_rotate` 0,13 s au lieu de 0,16 s, avec les mêmes coordonnées.

`geo_area` calcule les arêtes de chaque anneau par `map`, que le moteur du 2026-12-26 (correctifs 44 à 47) évalue en
une seule passe, puis les trie comme un vecteur. Sur 13 340 multipolygones avec 2 fils, il prend 0,88 s au lieu de
0,93 s, avec les mêmes superficies.

La somme par paires (`_gs_sum`) additionne les mêmes valeurs dans le même ordre, niveau par niveau, en environ
2 log2(n) appels au lieu de 2n. La forme de la somme ne dépend que de la longueur, et le moteur du 2026-12-26
(correctif 49) la calcule une fois par longueur. Sur 2 fils, l'indice de Moran sur les k plus proches voisins prend
ainsi 0,30 s au lieu de 1,33 s, l'ellipse de l'écart type 0,41 s au lieu de 1,10 s, et la largeur de bande du noyau
0,28 s au lieu de 1,15 s, avec les mêmes résultats. Enfin, pour les bandes des polygones que préparent les prédicats
de point dans un polygone, la première et la dernière bande de chaque arête s'obtiennent par `map`.

**Corrigé** (voir [Résultats à recalculer](#results-to-compute-again))
- `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects` et `st_disjoint`, appliqués à un point et
  à un polygone en coordonnées projetées (des mètres, comme en EPSG:32198), donnaient des réponses fausses sans
  erreur : sur la grille de 1e-7 degré, les produits du test exact débordaient d'un `int64`. Un polygone dont une
  coordonnée dépasse 360 reçoit désormais une grille à sa propre échelle (le centimètre, pour des mètres), et les
  réponses sont exactes ; en longitude et en latitude, elles restent les mêmes (voir
  [Prédicats](super-sql/functions/st_predicates.md)). Commit `842c884`, 2026-12-25.
- Sur des coordonnées projetées (des mètres, comme en EPSG:32198), les mesures `st_area`, `st_length`,
  `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin`, `st_distancesphere`, `st_closestpoint` et
  `st_shortestline` effectuaient un calcul géodésique sur des valeurs interprétées comme des degrés : leurs résultats
  étaient erronés, sans erreur signalée. Une géométrie dont une coordonnée dépasse 360 se mesure désormais dans le plan, dans l'unité de ses
  coordonnées, comme le fait PostGIS sur `geometry` ; en longitude et en latitude, les réponses restent les mêmes.
  Limite connue : des coordonnées projetées toutes inférieures à 360 sont interprétées comme des degrés (voir
  [Mesures](super-sql/functions/st_measures.md)). Commit `31a3655`, 2026-12-25.
- La même règle s'applique désormais aux calculs qui demeuraient géodésiques sur des coordonnées projetées : `st_azimuth`,
  `st_project`, `st_lineinterpolatepoint`, `st_linesubstring`, `st_linelocatepoint`, `st_segmentize` et les
  opérateurs `geo_area`, `geo_near_boxes` et `geo_point_distance` calculent dans le plan sur une géométrie dont une
  coordonnée dépasse 360, comme PostGIS sur `geometry` ; en longitude et en latitude, les réponses restent les
  mêmes. Commit `6010b8c`, 2026-12-26.

**Limites** : les zone maps n'élaguent pas sur les éléments d'un tableau ; un filtre sur `bbox` lit donc
chaque trame. Les couches ne sont pas triées selon une clé spatiale au chargement. Avec une couche projetée, les
opérateurs de superficie d'intersection (`geo-area.spq`) restent géodésiques et attendent la longitude et la
latitude ; `geo_knn`, `geo_dbscan` et les opérateurs de Voronoï, qui les attendaient aussi, refusent une telle
couche avec une erreur depuis le 2026-12-26 (voir ci-dessus).

## Version 2.0.0, 2026-12-23 : des types nommés pour les genres de géométrie {#version-200-2026-12-23-named-types-for-the-kinds-of-geometry}

**Nouveau**
- Chaque genre de géométrie reçoit son propre type nommé, dans un nouveau fichier, `geo-types.spq`. Enregistrée
  sous forme typée, une couche de polygones occupe moitié moins de mémoire.
- [geo_typed et geo_untyped](super-sql/typed-geometries.md) convertissent le GeoJSON en forme typée et inversement,
  membres étrangers compris ; `geo_typed_as` type une colonne relue depuis Parquet ou Arrow.
- `geo_kind`, `geo_coords`, `geo_parts` et `geo_foreign` lisent une géométrie sous l'une ou l'autre forme.

**Modifié**
- **Un fichier de plus à inclure** : ajoutez `-I geo-types.spq` à toute commande qui énumère ses fichiers (voir
  [Migrer vers la 2.0](migration-2.0.md)).
- **Chaque fonction accepte l'une ou l'autre forme**, et une géométrie calculée à partir d'un argument en conserve
  la forme : une requête sur des couches GeoJSON produit le même JSON qu'auparavant.
- **Les constructeurs et les lecteurs renvoient la forme typée** (`st_point`, `st_geomfromtext`, `geo_hex_bin`, …).
  Pour obtenir du GeoJSON, employez `geo_untyped` ou `st_asgeojson` (voir
  [Ce que renvoient les constructeurs](migration-2.0.md#what-the-constructors-return)).
- **Les géométries non valides sont refusées** par une erreur unique, `{message, on}`, dans chaque fonction. Une
  bbox ou un membre `null` est traité comme absent.
- **Les superficies donnent les mêmes octets à chaque exécution**, et leurs lignes sont produites dans l'ordre de `a, b`.

**Amélioré** : sur une couche enregistrée sous forme typée, la 2.0 s'exécute à la vitesse de la 1.x, avec la même
mémoire (sur 115 opérations, 0,98 de son temps et 0,99 de sa mémoire, en moyenne géométrique). Sur des couches
GeoJSON, elle prend 13 % plus de temps et 11 % plus de mémoire, surtout dans les petites fonctions, où vérifier et
typer chaque argument coûte plus cher que le calcul lui-même (voir [La 2.0 par rapport à la 1.x](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md#extension-20-against-1x)).

**Limites** : la forme typée reste interne à SuperDB ; une page, un fichier ou un modèle qui attend du GeoJSON
l'obtient avec `geo_untyped`.

## Statistique spatiale, lot 3, et deux correctifs (2026-12-23, fusionné à `c2586ef`, compris dans la 2.0.0) {#spatial-statistics-lot-3-and-two-fixes-2026-12-23-merged-at-c2586ef-part-of-200}

**Nouveau** : des opérateurs, chacun vérifié par rapport à R (plus grand écart relatif : 2e-10) :
- le krigeage et sa validation croisée : [geo_krige_points, geo_krige_cv et geo_idw_cv](super-sql/operators/geo_krige.md)
  (gstat) ;
- le risque relatif et sa largeur de bande : [geo_relrisk et geo_relrisk_bw](super-sql/operators/geo_relrisk.md) (spatstat) ;
- la spline de plaque mince : [geo_tps_points](super-sql/operators/geo_tps.md) (fields).

**Modifié**
- **Les tables de la base de données ne se lisent que sous `super db`** (fusionné à `d7c1e6a`). Les 68 opérateurs
  qui lisent des jeux de données préparés (pondérations, index spatial, plus proches voisins) les lisent désormais
  sur la branche `main`. Sous `super -c`, ils s'interrompent sur une erreur au lieu de produire des résultats erronés.
  Sous `super db`, les résultats ne changent pas.
- **Les mêmes résultats, au bit près, à chaque exécution.** C'est désormais vrai aussi pour le plan parallèle de
  `super db`.
- **Les entrées incorrectes sont refusées.** Un identifiant présent deux fois, ou une longitude ou une latitude hors
  bornes, provoque une erreur unique qui le nomme. La règle vaut pour les lots 1 à 3.
- **EPSG 900913**, l'ancien code de Web Mercator, est désormais refusé par les opérateurs planaires, comme 3857
  l'était déjà.
- **geo_idw et geo_idw_points** varient de 3e-15 au plus.

**Corrigé** (voir [Résultats à recalculer](#results-to-compute-again))
- **geo_intersection_area et geo_area_shares** renvoient une erreur au lieu d'une superficie erronée quand les
  parties d'un polygone se chevauchent ou qu'un polygone traverse l'antiméridien. Les parties qui n'ont qu'une
  arête en commun se mesurent désormais correctement ; auparavant, leurs superficies étaient plusieurs fois trop
  grandes. Sur des couches valides, les superficies ne changent pas.

**Limites** : le krigeage accepte au plus 300 points par cible, et la spline au plus 500 points.

## Statistique spatiale, lot 2 (2026-12-22, sur `main`, compris dans la 2.0.0) {#spatial-statistics-lot-2-2026-12-22-on-main-part-of-200}

**Nouveau** : des opérateurs, chacun vérifié par rapport à R :
- spdep : [geo_moran_mc, geo_lisa_perm](super-sql/operators/geo_moran_mc.md), [geo_geary](super-sql/operators/geo_geary.md),
  [geo_joincount](super-sql/operators/geo_joincount.md) et [geo_lee](super-sql/operators/geo_lee.md) ;
- spatstat : [geo_kest](super-sql/operators/geo_kest.md) et [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md) ;
- gstat : [geo_idw, geo_idw_points](super-sql/operators/geo_idw.md), [geo_variogram, geo_variogram_fit](super-sql/operators/geo_variogram.md) ;
- GWmodel : [geo_gwss](super-sql/operators/geo_gwss.md), [geo_gwr, geo_gwr_bw](super-sql/operators/geo_gwr.md) ;
- sfdep : [geo_emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md), avec par défaut les règles d'ArcGIS Pro ;
- la loi du khi-deux : [geo_chisq_sf, geo_chisq_cdf](super-sql/functions/geo_norm.md#the-chi-squared-distribution).

**Modifié**
- **Les opérateurs planaires exigent une projection en mètres.** Ils refusent les degrés (4326, 4269, 4617) et Web
  Mercator (3857).
- **Les valeurs infinies sont refusées.** +Inf, -Inf et les valeurs au-delà de ±1e150 provoquent une erreur pour
  leur ligne, comme NaN le faisait déjà, y compris dans le lot 1. Aucune statistique ne vaut NaN ni l'infini.
- **Les mêmes résultats, au bit près, à chaque exécution.** Les valeurs varient d'au plus 1e-11 par rapport aux
  versions antérieures.

**Corrigé** (voir [Résultats à recalculer](#results-to-compute-again))
- **[geo_weights_row](super-sql/operators/geo_weights.md)** (`3ac5f9e`) : elle renvoyait 0 pour des pondérations
  entières, depuis le lot 1.
