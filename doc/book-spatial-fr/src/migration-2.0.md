# Migrer vers la 2.0 {#migrating-to-20}

La version 2.0.0 de l'extension (2026-12-23) donne aux genres de géométrie leurs propres
types nommés (`Point`, `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`,
`MultiPolygon`, `GeometryCollection`, dans `geo-types.spq`). Une géométrie a
deux formes : la forme GeoJSON, comme avant, et la forme typée, où le genre
est dans le type de la valeur (voir
[Requêtes sur les géométries typées](super-sql/typed-geometries.md)).

Chaque fonction et chaque opérateur accepte l'une ou l'autre forme. Une géométrie calculée à partir d'un
argument a la forme de cet argument, de sorte qu'une requête sur des couches GeoJSON donne
le même JSON qu'avant. Le GeoJSON reste accepté en entrée.

## En résumé {#in-short}

Une requête sur des couches GeoJSON donne le même JSON qu'avant. Ce qui peut demander une intervention :

| Situation | 1.x | 2.0 | Que faire |
|---|---|---|---|
| une commande énumère à la main les fichiers de la bibliothèque | `-I geo.spq -I geo-rel.spq -I st.spq` | s'arrête : `no such type name: "Polygon"` | ajouter `-I geo-types.spq` ([plus bas](#one-more-file--i-geo-typesspq)) |
| un constructeur ou un lecteur (`st_point`, `st_geomfromtext`, `geo_hex_bin`…) | forme GeoJSON | forme typée | rien à l'intérieur de SuperDB ; `geo_untyped` ou `st_asgeojson` là où le GeoJSON en sort ([plus bas](#what-the-constructors-return)) |
| une requête lit `geometry.type` | le genre | ce champ n'existe pas dans la forme typée | `geo_kind(geometry)`, sur l'une ou l'autre forme |
| sorties attendues en SUP | `[0,0]` | `[0.,0.]` pour une géométrie calculée à partir de GeoJSON | mettre à jour les sorties attendues ; la sortie JSON ne change pas |
| une géométrie de mauvaise profondeur, des chaînes, des null, une position trop courte | un résultat, ou un échec plus loin | l'erreur `geo_typed: not a valid …` | un test qui vérifie un message d'erreur vérifie le nouveau |
| un opérateur de table ou un script pilote rencontre une géométrie non valide | la ligne écartée | la ligne, avec l'erreur pour valeur | filtrer avec `is_error`, ou réparer d'abord |
| `geo-overlay.sh` avec un côté sans polygone | s'arrête : `empty transaction` | l'autre côté seul, code de sortie 0 | rien |

**Scripts et tests.** Les changements qui brisent un script sont ceux de la première et de la troisième ligne ; ceux
qui brisent un test sont les sorties attendues en SUP, les messages d'erreur, et les lignes qui sortent là où la 1.x
les écartait. Les détails suivent.

## Un fichier de plus : `-I geo-types.spq` {#one-more-file--i-geo-typesspq}

Presque chaque fichier demande désormais `geo-types.spq` : `geo.spq`, `st.spq` et donc
presque tout ce qui les emploie, `geo-stats.spq` et `geo-points.spq`
compris (voir `lib/DEPENDS`). Une commande qui énumère ses fichiers à la main ajoute
une option, n'importe où parmi les autres :

```text
super -I geo.spq -I geo-rel.spq -I st.spq ...                    # 1.x
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq ...   # 2.0
```

Sans elle, la requête s'arrête avant de s'exécuter, avec des erreurs qui nomment les
types et les fonctions manquants :

```text
$ super -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_area(st_makeenvelope(0, 0, 1, 1))"
no such type name: "Polygon" in st.spq at line …, column …:
...
no such function in st.spq at line …, column …:
fn st_area(garea2): ( _st_area_t(garea2, _gt_in(garea2)) )
                                         ~~~~~~~~~~~~~~
```

`scripts/geo-lib.sh`, qu'emploient les scripts pilotes, lit `lib/DEPENDS` et ne demande
aucun changement.

## L'aller-retour {#the-round-trip}

`geo_typed` convertit une géométrie GeoJSON dans sa forme typée, et `geo_untyped`
la reconvertit. L'aller-retour redonne l'entrée, membres étrangers
(`crs`, …) et bbox compris :

```mdtest-command dir=lib
super -I geo-types.spq -j -c "values geo_untyped(geo_typed({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]],bbox:[0,0,1,1],crs:'EPSG:4326'}))"
```
```mdtest-output
{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]],"bbox":[0,0,1,1],"crs":"EPSG:4326"}
```

Une couche peut être enregistrée sous forme typée, ce qui réduit de moitié sa taille en mémoire pour les polygones,
et écrite en GeoJSON avec `geo_untyped` :

```text
super -I geo-types.spq -o layer.bsup -c "values {...this, geometry:geo_typed(geometry)}" layer.json
super -I geo-types.spq -j -c "values {...this, geometry:geo_untyped(geometry)}" layer.bsup > layer.geojson
```

`geo_typed_feature` et `geo_typed_collection` font de même pour une Feature
et une FeatureCollection, et `geo_untyped_feature` et
`geo_untyped_collection` les réécrivent. Parquet et Arrow ne prennent que la
forme GeoJSON (voir [Parquet et Arrow](super-sql/typed-geometries.md#parquet-and-arrow)).

## Ce qui change {#what-changes}

* **Sortie SUP** : une géométrie calculée à partir d'un argument GeoJSON a des
  coordonnées float64, imprimées `[0.,0.]` là où la 1.x imprimait `[0,0]`. La sortie JSON est
  la même.
* **Les entrées non valides sont refusées plus tôt** : des coordonnées de mauvaise profondeur,
  des chaînes, des booléens, des null, ou une position de moins de 2 nombres (`[]`
  ou `[x]` dans une ligne ou un anneau, `[x]` comme Point ; `[]` reste le Point
  vide) donnent « geo_typed: not a valid Polygon » (et les messages
  semblables) dans chaque fonction, là où la 1.x calculait quelque chose ou échouait plus
  loin. Un script qui teste un message d'erreur teste le nouveau.
* **Une bbox mal formée fait refuser la géométrie**, plus strictement que
  PostGIS, qui ignore la bbox. Une bbox `null` est lue comme absente, sur une
  géométrie, une Feature ou une FeatureCollection, sans distinction.
* **`coordinates` dans une GeometryCollection, ou `geometries` dans un autre
  genre**, est refusé, avec un message qui nomme le membre (RFC 7946,
  section 7.1). Un tel membre `null` est lu comme absent : Parquet écrit en null les membres
  qui manquent à une ligne, dans une couche qui mélange les genres.
* **Null donne null** dans les fonctions d'écriture (`st_asbinary(null)` et les autres), comme
  PostGIS.
* **Les opérateurs de table qui prennent des polygones** (`geo_area`,
  `geo_point_on_surface`, `geo_maximum_inscribed_circle`,
  `geo_dp_vertices`, `geo_makevalid_segments`) donnent une erreur, `{message,
  on}`, pour une valeur qui n'est pas une géométrie valide (l'erreur de `geo_typed`)
  ou qui est d'un autre genre (« geo_area: a Polygon or a MultiPolygon is
  expected »), là où la 1.x écartait la ligne : dans les champs de valeur de la ligne
  pour les trois premiers (`{pid, a}`, `{pid, x, y}`, `{fid, center, nearest,
  radius}` : un `JOIN` SQL sur la clé résout encore les colonnes), et comme la
  ligne elle-même pour les deux étapes. `geo_point_on_surface` d'une
  LineString donne cette erreur, et d'un polygone vide aucune ligne ; la 1.x donnait
  `{x: null, y: null}` pour les deux. Une géométrie null ou vide ne donne aucune ligne,
  comme le disent leurs pages.
* **L'ordre des membres** : une géométrie calculée à partir d'un argument GeoJSON
  écrit `type`, puis `coordinates` (ou `geometries`), puis
  `bbox`, puis les membres étrangers, quel que soit leur ordre dans l'argument
  (`{"type":"Point","bbox":[...],"coordinates":[...]}` revient avec
  `bbox` après `coordinates`). Les lecteurs JSON n'en dépendent pas.
* **Les scripts pilotes de `scripts/`** donnent la forme de leur entrée : GeoJSON en entrée,
  GeoJSON en sortie, octet pour octet comme la 1.x en JSON (en BSUP, `geo-subdivide.sh`
  garde des coordonnées float64) ; typé en entrée, typé en sortie ; jamais un mélange dans
  une même sortie (une couche qui a au moins une géométrie GeoJSON donne du GeoJSON).
  Une règle pour chaque script pilote : jamais une ligne perdue sans signal. Une
  géométrie null ou absente, non valide, ou d'un genre que le script pilote
  ne traite pas donne sa ligne avec l'erreur, là où la 1.x l'écartait :
  `{fid, geometry: the error}` pour `geo-makevalid.sh` (Polygon et
  MultiPolygon seulement), `geo-buffer.sh` (pas une GeometryCollection),
  `geo-subdivide.sh` (tout genre), `geo-concavehull.sh` (pas une
  GeometryCollection, pas vide) ; `{g, geometry: the error}` pour
  `geo-build.sh -polygons` (Polygon et MultiPolygon, pas vides) ;
  `{a, geometry: the error}` (`{b, …}` pour B) pour `geo-overlay.sh`
  (Polygon et MultiPolygon seulement), après les résultats, par côté et par fid.
  `geo-overlay.sh` avec un côté resté sans polygone donne le résultat
  de l'autre côté seul (rien pour une intersection, A pour une
  différence) et le code de sortie 0, là où la 1.x s'arrêtait sur « empty transaction ».
  `geo-frechet.sh` donne `d` sous forme d'erreur quand une géométrie de la paire est
  null ou absente (1.x : une erreur en cascade, « sqrt: error value
  encountered ») ; une géométrie vide donne encore null. `geo-build.sh` sur
  des segments, `geo-kmeans.sh` (des nombres) et le géocodeur (des adresses)
  ne lisent aucune géométrie.
* **Requêtes sur des couches typées** : `geometry.type` n'existe pas dans la forme
  typée. Employez `geo_kind(geometry)`, qui fonctionne sur les deux formes, ou
  `nameof(geometry)` sur la forme typée. Le vérificateur de types refuse un champ
  que seuls certains genres ont (`coordinates`, `geometries`) hors d'une
  expression conditionnelle : `geo_coords` et `geo_parts` les lisent sur l'une ou l'autre forme :

```text
where geometry.type == 'Polygon'                  # 1.x, forme GeoJSON seulement
where geo_kind(geometry) == 'Polygon'             # 2.0, l'une ou l'autre forme
values len(geometry.coordinates)                  # 1.x
values len(geo_coords(geometry))                  # 2.0, l'une ou l'autre forme
```


```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed({type:'LineString',coordinates:[[0,0],[1,1]]}), {type:'Point',coordinates:[2,3]} | values {kind:geo_kind(this), n:len(geo_coords(this))}"
```
```mdtest-output
{kind:"LineString",n:2}
{kind:"Point",n:2}
```

## Ce que renvoient les constructeurs {#what-the-constructors-return}

Une fonction qui construit une géométrie à partir de nombres, de texte ou d'octets n'a pas
d'argument géométrique dont elle pourrait suivre la forme. Dans la 2.0, les constructeurs
et les lecteurs (`st_point`, `st_makepoint`, `st_makeenvelope`,
`st_geomfromtext`, `st_geomfromewkt`, `st_geomfromwkb`,
`st_geomfromewkb`, `st_geomfromgeojson`, `st_pointfromgeohash`,
`st_linefromencodedpolyline`, `geo_fromflatgeobuf`,
`geo_from_geoarrow`), et les opérateurs qui construisent des géométries à partir de
nombres (`geo_hex_bin`, `geo_square_grid`, `geo_build_polygons`,
`geo_dp_rebuild`, qui reconstruit les polygones simplifiés à partir des
sommets conservés, …),
renvoient la forme typée ; la 1.x renvoyait la forme GeoJSON. Les coordonnées
sont les mêmes ; le genre est dans le type plutôt que dans le champ :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_point(-71.2, 46.8)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

Chaque fonction accepte ce résultat tel quel. Là où le GeoJSON doit sortir de
SuperDB (une carte, une page Web, un fichier `.geojson`), appelez `geo_untyped` à
cette frontière, ou écrivez-le avec `st_asgeojson` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -j -c "values geo_untyped(st_point(-71.2, 46.8))"
```
```mdtest-output
{"type":"Point","coordinates":[-71.2,46.8]}
```

Une application qui a besoin des sorties de la 1.x partout, par exemple un
service public dont les clients lisent du GeoJSON, peut les garder en remplaçant deux
définitions de `geo-types.spq` dans sa propre copie de la bibliothèque :

```
fn _gt_build(gbk, gbc): ( _gt_build_j(gbk, gbc) )
fn _gt_emit(gem): ( _gt_emit_j(gem) )
```

Chaque constructeur passe par l'une de ces deux définitions, si bien que le remplacement
redonne la forme GeoJSON, octet pour octet ; les exemples du livre passent
avec lui, sans changement par rapport à la 1.x. Les fonctions qui prennent une géométrie
renvoient toujours la forme de leur argument.

## Limites conservées de la 1.x {#limits-kept-from-1x}

* `st_srid` et `st_setsrid` ne vérifient pas leur argument : une valeur qui
  n'est pas une géométrie donne un résultat, et non une erreur, comme dans la 1.x.
* `geo-subdivide.sh` échoue après 30 découpes sur un carré troué, comme dans la
  1.x.
* `geo-overlay.sh difference` écarte un polygone non valide (un nœud papillon)
  dont le résultat sort vide, comme dans la 1.x : exécutez `geo-makevalid.sh` avant
  la superposition.
