# Changements {#changes}

Ce qu'apporte chaque version, en bref. Pour chaque changement, les mesures, les cas limites et la façon dont il a été
vérifié se trouvent dans le [journal des changements sur GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/CHANGELOG.md).
La version 2.0.0 est la seule version numérotée ; les autres changements sont datés par le commit qui les a apportés
dans `main`.

Chaque entrée classe ses éléments sous les mêmes intertitres, ceux qui s'appliquent :
- **Nouveau** : fonctions, opérateurs et pages ;
- **Modifié** : ce qu'une requête existante peut remarquer (une autre sortie, une erreur là où il y avait un
  résultat) ; un script ou un test peut demander une mise à jour ;
- **Amélioré** : les mêmes résultats, plus vite ou avec moins de mémoire ;
- **Corrigé** : des résultats faux corrigés ; ceux qui venaient sans erreur figurent aussi dans le tableau ci-dessous ;
- **Limites** : ce qu'on sait ne pas fonctionner encore.

## Résultats à recalculer {#results-to-compute-again}

Ces défauts donnaient des résultats faux **sans erreur**. Un résultat calculé avant le correctif, dans la situation
de la deuxième colonne, doit être recalculé ; les autres résultats ne sont pas touchés.

| Résultats | Faux quand | Corrigé dans `main` | Versions touchées |
|---|---|---|---|
| `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`, `st_disjoint` d'un point et d'un polygone | le polygone est en coordonnées projetées (mètres) | [`842c884`](https://github.com/gillesclement1/superdb-spatial-extension/commit/842c884), 2026-12-25 | 2.0.0 et antérieures |
| `st_area`, `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin`, `st_distancesphere`, `st_closestpoint`, `st_shortestline` | la géométrie est en coordonnées projetées | [`31a3655`](https://github.com/gillesclement1/superdb-spatial-extension/commit/31a3655), 2026-12-25 | 2.0.0 et antérieures |
| `st_azimuth`, `st_project`, `st_lineinterpolatepoint`, `st_linesubstring`, `st_linelocatepoint`, `st_segmentize`, et les opérateurs `geo_area`, `geo_near_boxes`, `geo_point_distance` | la géométrie est en coordonnées projetées | [`6010b8c`](https://github.com/gillesclement1/superdb-spatial-extension/commit/6010b8c), 2026-12-26 | 2.0.0 et antérieures |
| [st_makepolygon](super-sql/functions/st_constructors.md#st_makepolygon), et la superficie, la longueur ou les tests calculés à partir de son polygone | la ligne n'est pas fermée, ou a moins de quatre positions ; désormais une erreur | [`216a808`](https://github.com/gillesclement1/superdb-spatial-extension/commit/216a808), 2026-12-26 | 2.0.0 et antérieures |
| [geo_knn, geo_knn_others](super-sql/operators/geo_knn.md), [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md), [geo_voronoi, geo_delaunay](super-sql/operators/geo_voronoi.md), et chaque statistique calculée à partir de leurs voisins | les points sont en coordonnées projetées ; désormais une erreur | [`216a808`](https://github.com/gillesclement1/superdb-spatial-extension/commit/216a808), 2026-12-26 | 2.0.0 et antérieures |
| [geo_locate](super-sql/operators/geo_locate.md), [geo_validate](super-sql/operators/geo_validate.md), [geo_intersection_area, geo_area_shares](super-sql/operators/geo_intersection_area.md), [geo_relate](super-sql/operators/geo_relate.md) et les autres opérateurs qui lisent les tables de `geo_prepare`, `geo_prepare_locate`, `geo_prepare_valid`, `geo_prepare_area` ou `geo_prepare_lines` | les polygones ou les lignes ont été préparés en coordonnées projetées ; désormais une erreur | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| `geo_intersection_area`, `geo_area_shares` | plusieurs couches ont été préparées par `geo_prepare_area` dans une même requête (un anneau pouvait prendre l'orientation de l'anneau d'une autre couche) | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| [st_geomfromtext, st_geomfromewkt](super-sql/functions/st_formats.md#st_geomfromtext), [st_geomfromwkb, st_geomfromewkb](super-sql/functions/st_binary.md#st_geomfromwkb-st_geomfromewkb), et la superficie, la longueur ou les tests calculés à partir de ce qu'elles lisent | un anneau n'est pas fermé, ou a moins de quatre positions ; désormais une erreur | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| toute fonction de la bibliothèque | la requête déclare à son niveau supérieur une constante qui porte le nom d'un champ qu'emploie la bibliothèque (`const b = …`) ; déclarez les constantes entre parenthèses ([Installation](getting-started/install.md#the-library)) | remède documenté dans [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 et antérieures |
| `st_intersects`, `st_covers`, `st_disjoint` d'un point et d'un polygone | le polygone est en coordonnées projetées et porte une boîte englobante enregistrée (`st_addbbox`), et le point se trouve à moins d'un centimètre à l'extérieur de cette boîte | [`6b265b8`](https://github.com/gillesclement1/superdb-spatial-extension/commit/6b265b8), 2026-12-26 | `main` depuis le 2026-12-25 (`842c884`), pas la 2.0.0 |
| `geo_intersection_area`, `geo_area_shares` | les parties d'un MultiPolygon ont une arête commune (superficies plusieurs fois trop grandes), ou se chevauchent, ou un polygone traverse l'antiméridien ; désormais juste pour les arêtes communes, et une erreur pour les deux autres cas | [`c2586ef`](https://github.com/gillesclement1/superdb-spatial-extension/commit/c2586ef), 2026-12-23 | antérieures à la 2.0.0 |
| les opérateurs qui lisent des jeux de données préparés (pondérations, index spatial, plus proches voisins) | exécutés sous `super -c` dans un dossier qui contient des fichiers portant le nom des tables | [`d7c1e6a`](https://github.com/gillesclement1/superdb-spatial-extension/commit/d7c1e6a), 2026-12-23 | antérieures à la 2.0.0 |
| [geo_weights_row](super-sql/operators/geo_weights.md), et chaque statistique calculée à partir de ses pondérations | les pondérations sont des entiers (elles sortaient à 0) | [`3ac5f9e`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3ac5f9e), 2026-12-22 | statistique spatiale, lot 1, antérieures à la 2.0.0 |

## 2026-12-26 : des résultats faux sans erreur, désormais des erreurs {#2026-12-26-wrong-results-without-an-error-now-errors}

**Corrigé**
- [st_makepolygon](super-sql/functions/st_constructors.md#st_makepolygon) d'une ligne qui n'est pas fermée, ou de
  moins de quatre positions, donnait un polygone, et `st_area` une superficie fausse sans erreur (un triangle de
  42,4 km² dont la dernière position était omise : 25 745 km²). C'est désormais l'erreur de `st_polygon`, comme dans
  PostGIS.
- Les lecteurs de WKT et de WKB, [st_geomfromtext et st_geomfromewkt](super-sql/functions/st_formats.md#st_geomfromtext),
  [st_geomfromwkb et st_geomfromewkb](super-sql/functions/st_binary.md#st_geomfromwkb-st_geomfromewkb), refusent
  désormais un anneau qui n'est pas fermé ou qui a moins de quatre positions, avec une erreur qui nomme la fonction,
  comme le fait PostGIS. `st_geomfromgeojson` lit encore un tel anneau tel quel, comme le fait `ST_GeomFromGeoJSON`
  de PostGIS : vérifiez une couche avec [geo_validate](super-sql/operators/geo_validate.md).
- [geo_prepare_knn, geo_knn, geo_knn_others](super-sql/operators/geo_knn.md),
  [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md),
  [geo_voronoi et geo_delaunay](super-sql/operators/geo_voronoi.md) prenaient des coordonnées projetées (des mètres,
  comme EPSG:32198) pour des degrés, et donnaient des voisins, des distances, des grappes et des cellules faux sans
  erreur. Un point dont la `lon` n'est pas dans [-180, 180] ou dont la `lat` n'est pas dans [-90, 90] est désormais
  une erreur qui nomme sa ligne, comme dans les opérateurs de statistique ; `geo_prepare_knn` l'écarte des tables.
  Convertissez d'abord une couche projetée avec `st_transform`. En longitude et latitude, les réponses sont les mêmes
  qu'avant.
- Les autres opérateurs préparés prenaient eux aussi des coordonnées projetées pour des degrés, sans erreur :
  [geo_locate](super-sql/operators/geo_locate.md) ne trouvait aucun polygone pour un point situé dans l'un d'eux,
  [geo_validate](super-sql/operators/geo_validate.md) trouvait le trou d'un carré de 100 km à l'extérieur de son
  anneau extérieur, et [geo_intersection_area](super-sql/operators/geo_intersection_area.md) ne trouvait aucune
  intersection. `geo_prepare`, `geo_prepare_locate`, `geo_prepare_valid`, `geo_prepare_area` et `geo_prepare_lines`
  refusent désormais un polygone ou une ligne qui a une position hors de [-180, 180] × [-90, 90], avec une erreur qui
  le nomme, et l'écartent des tables.
- `geo_prepare_area` de plusieurs couches dans une même requête pouvait orienter un anneau d'après les anneaux de même
  numéro des autres couches, et donner une erreur ou une superficie fausse ; chaque couche est désormais orientée
  séparément.
- `geo_knn` et `geo_knn_others` avec N = 0 arrêtaient la requête ; ils donnent désormais l'erreur sur N.
- Une constante déclarée au début d'une requête (`const b = 1`) remplace le champ du même nom dans la bibliothèque,
  qui partage la portée de la requête : `st_contains` pouvait donner une réponse fausse. Déclarez vos constantes entre
  parenthèses (voir [Installation](getting-started/install.md#the-library)).
- Avec une [boîte englobante enregistrée](super-sql/functions/st_bbox.md#the-stored-bounding-box) sur un polygone en
  coordonnées projetées, le test de la boîte arrondissait le point et la boîte sur la grille de 1e-7, alors que le
  test exact des coordonnées projetées travaille au centimètre : un point à moins d'un centimètre à l'extérieur de la
  boîte était à l'extérieur pour le test de la boîte et sur la frontière pour le test exact, et `st_intersects`,
  `st_covers` et `st_disjoint` répondaient différemment avec et sans `st_addbbox`. Le test de la boîte emploie
  désormais la grille du test exact. Le cas de validation d'un carré projeté et de sept points autour de lui donnait
  3 différences ; il n'en donne aucune. Commit `6b265b8`.

## 2026-12-25 : boîte englobante enregistrée, fils d'exécution, primitives génériques de tableaux (demande le moteur expérimental) {#2026-12-25-stored-bounding-box-threads-generic-array-primitives-needs-the-experimental-engine}

Ce n'est pas une version : la bibliothèque sur `main` demande le moteur expérimental, `superdb/super` à `4d8853bce`
avec les correctifs de la branche `spatial-engine` (voir [Installation](getting-started/install.md)).

**Nouveau**
- [st_addbbox, st_dropbbox et st_hasbbox](super-sql/functions/st_bbox.md#st_addbbox) enregistrent, retirent et
  testent le membre `bbox` du GeoJSON (RFC 7946, section 5).
- Avec une bbox enregistrée, `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`, `st_disjoint`
  et `st_dwithin` écartent un point situé hors de la boîte sans le calcul exact, et les fonctions de `st_xmin` à
  `st_expand` lisent la boîte (voir [La boîte englobante enregistrée](super-sql/functions/st_bbox.md#the-stored-bounding-box)).
- [L'indexation spatiale à la manière de l'ADM](spatial-indexing.md) : ce que donnent aujourd'hui la boîte
  enregistrée, une couche triée et les cartes de zones, et ce qui reste à faire.

**Modifié**
- **Les mêmes réponses, erreurs comprises**, avec et sans bbox enregistrée (`validation/bbox/validate.sh`).
- **La boîte est tenue pour juste** : une bbox qui ne contient pas sa géométrie donne des réponses fausses.
  Recalculez-la avec `st_addbbox` après avoir changé les coordonnées, ou retirez-la avec `st_dropbbox`.
- **geo_knn, geo_knn_others et geo_dbscan donnent leurs lignes triées** (par `pid`, puis par `rang`), quel que soit
  le nombre de fils d'exécution.
- **Les mesures, les prédicats de point dans un polygone, le WKB et les transformations affines demandent le moteur
  expérimental** : sur une version officielle, une requête qui les appelle s'arrête sur `no such function`.

**Amélioré** : avec `SUPER_THREADS=2`, les tests de point dans un polygone, les superficies, les longueurs et
`st_dwithin` s'exécutent de 1,4 à 1,7 fois plus vite, pour à peu près le même temps processeur ; avec une bbox
enregistrée, 50 000 points comparés à la boîte de Montréal prennent 0,03 s au lieu de 2,15 s (voir
[Bancs d'essai](benchmarks.md#summary-by-family)). `geo_point_on_surface` calcule chaque géométrie par une fonction
de sa ligne au lieu de jointures, de sorte que les lignes se répartissent entre les fils d'exécution : sur 13 340
multipolygones, 0,25 s au lieu de 0,55 s sur 2 fils et 0,15 s au lieu de 0,51 s sur 14, avec les mêmes points ; la
limite de 4 096 traversées de la ligne de balayage par polygone disparaît. `st_extent`, les fonctions de `st_xmin` à
`st_ymax`, `st_envelope` et `st_expand` prennent la boîte de chaque géométrie sans copier ses positions dans un seul
tableau : `st_extent` sur 98 groupes de multipolygones, 0,10 s au lieu de 0,14 s sur 2 fils, avec les mêmes boîtes.
`st_affine`, `st_translate`, `st_scale`, `st_rotate` et `st_rotate_origin` déplacent chaque position par une fonction
purement arithmétique, que le moteur du 2026-12-26 évalue en une passe : sur 13 340 multipolygones avec 2 fils,
`st_affine` prend 0,16 s au lieu de 0,20 s et `st_rotate` 0,13 s au lieu de 0,16 s, avec les mêmes coordonnées.
`geo_area` calcule les arêtes de chaque anneau par `map`, que le moteur du 2026-12-26 (correctifs 44 à 47) évalue en
une passe, et les trie comme un vecteur : sur 13 340 multipolygones avec 2 fils, 0,88 s au lieu de 0,93 s, avec les
mêmes superficies. La somme par paires (`_gs_sum`) additionne les mêmes
valeurs dans le même ordre, niveau par niveau, en environ 2 log2(n) appels au lieu de 2n, et la forme de la somme
dépend de la seule longueur, que le moteur du 2026-12-26 (correctif 49) calcule une fois par longueur : sur 2 fils,
l'indice de Moran sur les k plus proches voisins prend 0,30 s au lieu de 1,33 s, l'ellipse de l'écart type 0,41 s au
lieu de 1,10 s et la largeur de bande du noyau 0,28 s au lieu de 1,15 s, avec les mêmes résultats. Les bandes des
polygones que préparent les prédicats de point dans un polygone prennent la première et la dernière bande de chaque
arête par `map`.

**Corrigé** (voir [Résultats à recalculer](#results-to-compute-again))
- `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects` et `st_disjoint` d'un point et d'un
  polygone en coordonnées projetées (des mètres, comme EPSG:32198) donnaient des réponses fausses sans erreur : sur la
  grille de 1e-7 degré, les produits du test exact dépassaient la capacité d'un `int64`. Un polygone qui a une
  coordonnée au-delà de 360 a désormais une grille à sa propre échelle (le centimètre pour des mètres), et les
  réponses sont exactes ; en longitude et latitude, elles sont les mêmes qu'avant (voir
  [Prédicats](super-sql/functions/st_predicates.md)). Commit `842c884`, 2026-12-25.
- Les mesures `st_area`, `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin`,
  `st_distancesphere`, `st_closestpoint` et `st_shortestline` sur des coordonnées projetées (des mètres, comme
  EPSG:32198) étaient géodésiques sur des valeurs prises pour des degrés, et fausses sans erreur. Une géométrie qui a
  une coordonnée au-delà de 360 est désormais mesurée dans le plan, dans les unités de ses coordonnées, comme PostGIS
  sur `geometry` ; en longitude et latitude, les réponses sont les mêmes qu'avant. Limite connue : des coordonnées
  projetées toutes inférieures à 360 sont prises pour des degrés (voir
  [Mesures](super-sql/functions/st_measures.md)). Commit `31a3655`, 2026-12-25.
- La même règle pour ce qui était encore géodésique sur des coordonnées projetées : `st_azimuth`, `st_project`,
  `st_lineinterpolatepoint`, `st_linesubstring`, `st_linelocatepoint`, `st_segmentize` et les opérateurs `geo_area`,
  `geo_near_boxes` et `geo_point_distance` sont planaires sur une géométrie qui a une coordonnée au-delà de 360, comme
  PostGIS sur `geometry` ; en longitude et latitude, les réponses sont les mêmes qu'avant. Commit `6010b8c`,
  2026-12-26.

**Limites** : les cartes de zones n'élaguent pas sur les éléments d'un tableau, donc un filtre sur `bbox` lit chaque
trame ; les couches ne sont pas triées par une clé spatiale au chargement. Avec une couche projetée, les opérateurs
de superficie d'intersection (`geo-area.spq`) sont encore géodésiques et attendent la longitude et la latitude ;
`geo_knn`, `geo_dbscan` et les opérateurs de Voronoï, qui les attendaient aussi, refusent une telle couche avec une
erreur depuis le 2026-12-26 (voir ci-dessus).

## Version 2.0.0, 2026-12-23 : des types nommés pour les genres de géométrie {#version-200-2026-12-23-named-types-for-the-kinds-of-geometry}

**Nouveau**
- Chaque genre de géométrie a son propre type nommé, dans un nouveau fichier, `geo-types.spq`. Une couche enregistrée
  sous forme typée prend moitié moins de mémoire pour les polygones.
- [geo_typed et geo_untyped](super-sql/typed-geometries.md) passent du GeoJSON à la forme typée et inversement,
  membres étrangers compris ; `geo_typed_as` type une colonne relue depuis Parquet ou Arrow.
- `geo_kind`, `geo_coords`, `geo_parts` et `geo_foreign` lisent une géométrie sous l'une ou l'autre forme.

**Modifié**
- **Un fichier de plus à inclure** : ajoutez `-I geo-types.spq` à une commande qui énumère ses fichiers (voir
  [Migrer vers la 2.0](migration-2.0.md)).
- **Chaque fonction accepte l'une ou l'autre forme**, et une géométrie calculée à partir d'un argument garde sa
  forme : une requête sur des couches GeoJSON donne le même JSON qu'avant.
- **Les constructeurs et les lecteurs renvoient la forme typée** (`st_point`, `st_geomfromtext`, `geo_hex_bin`, …).
  Pour obtenir du GeoJSON, employez `geo_untyped` ou `st_asgeojson` (voir
  [Ce que renvoient les constructeurs](migration-2.0.md#what-the-constructors-return)).
- **Les géométries non valides sont refusées** avec une seule erreur, `{message, on}`, dans chaque fonction. Une
  bbox ou un membre `null` est lu comme absent.
- **Les superficies donnent les mêmes octets à chaque exécution**, et leurs lignes viennent dans l'ordre de `a, b`.

**Amélioré** : sur une couche enregistrée sous forme typée, la 2.0 s'exécute à la vitesse de la 1.x, avec la même mémoire (sur 115 opérations, 0,98 de son temps
et 0,99 de sa mémoire, en moyenne géométrique) ; sur des couches GeoJSON, elle prend 13 % plus de temps et 11 % plus de mémoire, surtout dans les
petites fonctions, où vérifier et typer chaque argument coûte plus que le calcul (voir [La 2.0 par rapport à la 1.x](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md#extension-20-against-1x)).

**Limites** : la forme typée reste à l'intérieur de SuperDB ; une page, un fichier ou un modèle qui attend du GeoJSON
l'obtient par `geo_untyped`.

## Statistique spatiale, lot 3, et deux correctifs (2026-12-23, fusionné à `c2586ef`, compris dans la 2.0.0) {#spatial-statistics-lot-3-and-two-fixes-2026-12-23-merged-at-c2586ef-part-of-200}

**Nouveau** : des opérateurs, chacun vérifié par rapport à R (plus grand écart relatif : 2e-10) :
- le krigeage et sa validation croisée : [geo_krige_points, geo_krige_cv et geo_idw_cv](super-sql/operators/geo_krige.md)
  (gstat) ;
- le risque relatif et sa largeur de bande : [geo_relrisk et geo_relrisk_bw](super-sql/operators/geo_relrisk.md) (spatstat) ;
- la spline de plaque mince : [geo_tps_points](super-sql/operators/geo_tps.md) (fields).

**Modifié**
- **Les tables de la base de données ne sont lues que sous `super db`** (fusionné à `d7c1e6a`). Les 68 opérateurs qui lisent des jeux de données préparés (pondérations,
  index spatial, plus proches voisins) les lisent désormais sur la branche `main`. Sous `super -c`, ils s'arrêtent sur
  une erreur au lieu de donner des résultats faux. Sous `super db`, les résultats ne changent pas.
- **Les mêmes résultats, au bit près, à chaque exécution.** C'est désormais vrai aussi pour le plan parallèle de
  `super db`.
- **Les entrées incorrectes sont refusées.** Un identifiant donné deux fois, ou une longitude ou une latitude hors
  limites, donne une seule erreur qui le nomme. Cela s'applique aux lots 1 à 3.
- **EPSG 900913**, l'ancien code de Web Mercator, est refusé par les opérateurs planaires, comme 3857 l'était déjà.
- **geo_idw et geo_idw_points** bougent de 3e-15 au plus.

**Corrigé** (voir [Résultats à recalculer](#results-to-compute-again))
- **geo_intersection_area et geo_area_shares** donnent une erreur au lieu d'une superficie fausse. Cela se produit
  quand les parties d'un polygone se chevauchent, ou quand un polygone traverse l'antiméridien. Les parties qui n'ont
  qu'une arête commune sont désormais mesurées correctement ; avant, elles donnaient des superficies plusieurs fois
  trop grandes.
  Sur des couches valides, les superficies ne changent pas.

**Limites** : le krigeage prend au plus 300 points par cible, et la spline au plus 500 points.

## Statistique spatiale, lot 2 (2026-12-22, sur `main`, compris dans la 2.0.0) {#spatial-statistics-lot-2-2026-12-22-on-main-part-of-200}

**Nouveau** : des opérateurs, chacun vérifié par rapport à R :
- spdep : [geo_moran_mc, geo_lisa_perm](super-sql/operators/geo_moran_mc.md), [geo_geary](super-sql/operators/geo_geary.md),
  [geo_joincount](super-sql/operators/geo_joincount.md) et [geo_lee](super-sql/operators/geo_lee.md) ;
- spatstat : [geo_kest](super-sql/operators/geo_kest.md) et [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md) ;
- gstat : [geo_idw, geo_idw_points](super-sql/operators/geo_idw.md), [geo_variogram, geo_variogram_fit](super-sql/operators/geo_variogram.md) ;
- GWmodel : [geo_gwss](super-sql/operators/geo_gwss.md), [geo_gwr, geo_gwr_bw](super-sql/operators/geo_gwr.md) ;
- sfdep : [geo_emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md), avec les règles d'ArcGIS Pro par défaut ;
- la loi du khi-deux : [geo_chisq_sf, geo_chisq_cdf](super-sql/functions/geo_norm.md#the-chi-squared-distribution).

**Modifié**
- **Les opérateurs planaires prennent une projection en mètres.** Les degrés (4326, 4269, 4617) et Web Mercator (3857)
  sont refusés.
- **Les valeurs infinies sont refusées.** +Inf, -Inf et les valeurs au-delà de ±1e150 donnent une erreur pour leur
  ligne, comme NaN le faisait déjà, dans le lot 1 aussi. Aucune statistique n'est NaN ni infinie.
- **Les mêmes résultats, au bit près, à chaque exécution.** Les valeurs bougent de 1e-11 au plus par rapport aux
  versions antérieures.

**Corrigé** (voir [Résultats à recalculer](#results-to-compute-again))
- **[geo_weights_row](super-sql/operators/geo_weights.md)** (`3ac5f9e`) : elle donnait 0 pour des pondérations
  entières, depuis le lot 1.
