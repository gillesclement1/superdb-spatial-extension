# Migrer vers la 2.0 {#migrating-to-20}

>[!NOTE]
> Cette page porte sur la version 2.0 et garde les noms de la 2.x (`st_area`, `geo_typed`, `-I geo-types.spq`). Leurs
> noms en 3.0 figurent à la page [Les deux packages](getting-started/packages.md#from-2x-names-to-30-names).

La version 2.0.0 de l'extension spatiale pour SuperDB (2026-12-23) attribue à chaque genre de géométrie son
propre type nommé (`Point`, `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`, `MultiPolygon`,
`GeometryCollection`, déclarés dans `geo-types.spq`). Une géométrie prend désormais l'une de deux formes : la forme
GeoJSON, comme auparavant, et la forme typée, où le genre de géométrie est inscrit dans le type de la valeur (voir
[Requêtes sur les géométries typées](super-sql/typed-geometries.md)).

Chaque fonction et chaque opérateur acceptent l'une ou l'autre forme. Une géométrie calculée à partir d'un argument
prend la forme de cet argument : une requête sur des couches GeoJSON produit donc le même JSON qu'auparavant. Le
GeoJSON reste accepté en entrée.

## En résumé {#in-short}

Une requête sur des couches GeoJSON produit le même JSON qu'auparavant. Voici les cas qui peuvent exiger une
intervention :

| Situation | 1.x | 2.0 | Action requise |
|---|---|---|---|
| une commande énumère explicitement les fichiers de la bibliothèque | `-I geo.spq -I geo-rel.spq -I st.spq` | arrêt sur `no such type name: "Polygon"` | ajouter `-I geo-types.spq` ([plus bas](#one-more-file--i-geo-typesspq)) |
| un constructeur ou un lecteur (`st_point`, `st_geomfromtext`, `geo_hex_bin`…) | forme GeoJSON | forme typée | rien à l'intérieur de SuperDB ; `geo_untyped` ou `st_asgeojson` là où le GeoJSON quitte SuperDB ([plus bas](#what-the-constructors-return)) |
| une requête lit `geometry.type` | le genre | ce champ n'existe pas dans la forme typée | `geo_kind(geometry)`, valable sur les deux formes |
| sorties attendues en SUP | `[0,0]` | `[0.,0.]` pour une géométrie calculée à partir de GeoJSON | mettre à jour les sorties attendues ; la sortie JSON ne change pas |
| une géométrie de mauvaise profondeur, des chaînes, des null, une position trop courte | un résultat, ou un échec plus loin | l'erreur `geo_typed: not a valid …` | un test qui vérifie un message d'erreur doit vérifier le nouveau |
| un opérateur de table ou un script de pilotage rencontre une géométrie non valide | la ligne est écartée | la ligne est conservée, avec l'erreur pour valeur | filtrer avec `is_error`, ou réparer d'abord |
| `geo-overlay.sh` avec un côté sans polygone | arrêt sur `empty transaction` | le résultat de l'autre côté seul, code de sortie 0 | rien |

**Scripts et tests.** Seules la première et la troisième ligne du tableau peuvent provoquer l'échec d'un script.
Un test, en revanche, peut échouer à cause des sorties attendues en SUP, des messages d'erreur, ou des lignes que la
1.x écartait et qui figurent désormais dans la sortie. Les sections suivantes en donnent le détail.

## Un fichier de plus : `-I geo-types.spq` {#one-more-file--i-geo-typesspq}

Presque tous les fichiers exigent désormais `geo-types.spq` : `geo.spq`, `st.spq`, et donc presque tout ce qui les
emploie, `geo-stats.spq` et `geo-points.spq` compris (voir `lib/DEPENDS`). Une commande qui énumère ses fichiers
explicitement doit ajouter une option, à n'importe quelle place parmi les autres :

```text
super -I geo.spq -I geo-rel.spq -I st.spq ...                    # 1.x
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq ...   # 2.0
```

Sans elle, la requête s'arrête avant même de s'exécuter, sur des erreurs qui nomment les types et les fonctions
manquants :

```text
$ super -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_area(st_makeenvelope(0, 0, 1, 1))"
no such type name: "Polygon" in st.spq at line …, column …:
...
no such function in st.spq at line …, column …:
fn st_area(garea2): ( _st_area_t(garea2, _gt_in(garea2)) )
                                         ~~~~~~~~~~~~~~
```

`scripts/geo-lib.sh`, qu'emploient les scripts de pilotage, lit `lib/DEPENDS` et ne demande donc aucun changement.

## L'aller-retour {#the-round-trip}

`geo_typed` convertit une géométrie GeoJSON en forme typée, et `geo_untyped` fait la conversion inverse.
L'aller-retour restitue l'entrée telle quelle, membres étrangers (`crs`, …) et bbox compris :

```sh
super -I geo-types.spq -j -c "values geo_untyped(geo_typed({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]],bbox:[0,0,1,1],crs:'EPSG:4326'}))"
```
```
{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]],"bbox":[0,0,1,1],"crs":"EPSG:4326"}
```

Vous pouvez enregistrer une couche sous forme typée, ce qui réduit de moitié l'espace mémoire qu'occupent les
polygones, puis l'écrire en GeoJSON avec `geo_untyped` :

```text
super -I geo-types.spq -o layer.bsup -c "values {...this, geometry:geo_typed(geometry)}" layer.json
super -I geo-types.spq -j -c "values {...this, geometry:geo_untyped(geometry)}" layer.bsup > layer.geojson
```

`geo_typed_feature` et `geo_typed_collection` font de même pour une Feature et une FeatureCollection, et
`geo_untyped_feature` et `geo_untyped_collection` les réécrivent en GeoJSON. Parquet et Arrow n'acceptent que la
forme GeoJSON (voir [Parquet et Arrow](super-sql/typed-geometries.md#parquet-and-arrow)).

## Changements de comportement {#what-changes}

* **Sortie SUP** : une géométrie calculée à partir d'un argument GeoJSON a des coordonnées float64, affichées
  `[0.,0.]` là où la 1.x affichait `[0,0]`. La sortie JSON reste la même.
* **Les entrées non valides sont refusées plus tôt** : des coordonnées de mauvaise profondeur, des chaînes, des
  booléens, des null, ou une position de moins de 2 nombres (`[]` ou `[x]` dans une ligne ou un anneau, `[x]` comme
  Point ; `[]` reste le point vide) provoquent, dans chaque fonction, l'erreur « geo_typed : not a valid Polygon »
  ou un message semblable. La 1.x produisait alors un résultat, ou échouait à une étape ultérieure. Un script qui teste
  un message d'erreur doit donc tester le nouveau.
* **Une bbox mal formée fait refuser la géométrie** : la règle est plus stricte que celle de PostGIS, qui ignore la
  bbox. Une bbox `null` est traitée comme absente, qu'elle appartienne à une géométrie, à une Feature ou à une
  FeatureCollection.
* **Un membre `coordinates` dans une GeometryCollection, ou `geometries` dans un autre genre**, est refusé par un
  message qui nomme le membre (RFC 7946, section 7.1). Un tel membre `null` est toutefois traité comme absent : dans
  une couche qui mélange les genres, Parquet écrit en null les membres qui manquent à une ligne.
* **Null donne null** dans les fonctions d'écriture (`st_asbinary(null)` et les autres), comme dans PostGIS.
* **Les opérateurs de table qui prennent des polygones** (`geo_area`, `geo_point_on_surface`,
  `geo_maximum_inscribed_circle`, `geo_dp_vertices`, `geo_makevalid_segments`) renvoient une erreur, `{message,
  on}`, pour une valeur qui n'est pas une géométrie valide (l'erreur de `geo_typed`) ou qui relève d'un autre genre
  (« geo_area : a Polygon or a MultiPolygon is expected »). La 1.x écartait alors la ligne. Pour les trois premiers
  opérateurs, l'erreur occupe les champs de valeur de la ligne (`{pid, a}`, `{pid, x, y}`, `{fid, center, nearest,
  radius}`), si bien qu'un `JOIN` SQL sur la clé résout encore les colonnes ; pour les deux étapes, elle tient lieu
  de ligne. Appliqué à une LineString, `geo_point_on_surface` renvoie cette erreur ; appliqué à un polygone vide, il
  ne renvoie aucune ligne. La 1.x donnait `{x: null, y: null}` dans les deux cas. Une géométrie null ou vide ne
  produit aucune ligne, comme l'indiquent les pages de ces opérateurs.
* **L'ordre des membres** : une géométrie calculée à partir d'un argument GeoJSON écrit `type`, puis `coordinates`
  (ou `geometries`), puis `bbox`, puis les membres étrangers, quel que soit leur ordre dans l'argument
  (`{"type":"Point","bbox":[...],"coordinates":[...]}` revient avec `bbox` après `coordinates`). Les lecteurs JSON
  ne dépendent pas de cet ordre.
* **Les scripts de pilotage du dossier `scripts/`** renvoient la forme de leur entrée : GeoJSON en entrée, GeoJSON en
  sortie, octet pour octet comme la 1.x en JSON (en BSUP, `geo-subdivide.sh` garde des coordonnées float64) ; typé en
  entrée, typé en sortie ; jamais de mélange dans une même sortie (une couche qui compte au moins une géométrie
  GeoJSON donne du GeoJSON).
  Une règle s'applique à chaque script de pilotage : aucune ligne n'est écartée sans signalement. Une géométrie null ou
  absente, non valide, ou d'un genre que le script de pilotage ne traite pas, est restituée avec sa ligne et l'erreur,
  alors que la 1.x l'écartait : `{fid, geometry: the error}` pour `geo-makevalid.sh` (Polygon et MultiPolygon
  seulement), `geo-buffer.sh` (sauf GeometryCollection), `geo-subdivide.sh` (tout genre), `geo-concavehull.sh` (ni
  GeometryCollection, ni géométrie vide) ; `{g, geometry: the error}` pour `geo-build.sh -polygons` (Polygon et
  MultiPolygon non vides) ; `{a, geometry: the error}` (`{b, …}` pour B) pour `geo-overlay.sh` (Polygon et
  MultiPolygon seulement), après les résultats, par côté et par fid.
  Quand un côté reste sans polygone, `geo-overlay.sh` renvoie le résultat de l'autre côté seul (rien pour une
  intersection, A pour une différence) avec le code de sortie 0, là où la 1.x s'arrêtait sur « empty
  transaction ». `geo-frechet.sh` renvoie `d` sous forme d'erreur quand une géométrie de la paire est null ou
  absente (la 1.x produisait une erreur en cascade, « sqrt : error value encountered ») ; une géométrie vide donne
  encore null. `geo-build.sh` sur des segments, `geo-kmeans.sh` (des nombres) et le géocodeur (des adresses) ne
  lisent aucune géométrie.
* **Requêtes sur des couches typées** : la forme typée n'a pas de champ `geometry.type`. Employez
  `geo_kind(geometry)`, qui fonctionne sur les deux formes, ou `nameof(geometry)` sur la forme typée. Le
  vérificateur de types refuse, hors d'une expression conditionnelle, un champ que seuls certains genres possèdent
  (`coordinates`, `geometries`) ; `geo_coords` et `geo_parts` lisent ces champs sur l'une ou l'autre forme :

```text
where geometry.type == 'Polygon'                  # 1.x, forme GeoJSON seulement
where geo_kind(geometry) == 'Polygon'             # 2.0, l'une ou l'autre forme
values len(geometry.coordinates)                  # 1.x
values len(geo_coords(geometry))                  # 2.0, l'une ou l'autre forme
```


```sh
super -I geo-types.spq -s -c "values geo_typed({type:'LineString',coordinates:[[0,0],[1,1]]}), {type:'Point',coordinates:[2,3]} | values {kind:geo_kind(this), n:len(geo_coords(this))}"
```
```
{kind:"LineString",n:2}
{kind:"Point",n:2}
```

## Ce que renvoient les constructeurs {#what-the-constructors-return}

Une fonction qui construit une géométrie à partir de nombres, de texte ou d'octets n'a aucun argument géométrique
dont elle pourrait reprendre la forme. Dans la 2.0, les constructeurs et les lecteurs (`st_point`, `st_makepoint`,
`st_makeenvelope`, `st_geomfromtext`, `st_geomfromewkt`, `st_geomfromwkb`, `st_geomfromewkb`,
`st_geomfromgeojson`, `st_pointfromgeohash`, `st_linefromencodedpolyline`, `geo_fromflatgeobuf`,
`geo_from_geoarrow`), ainsi que les opérateurs qui construisent des géométries à partir de nombres (`geo_hex_bin`,
`geo_square_grid`, `geo_build_polygons`, `geo_dp_rebuild`, qui reconstruit les polygones simplifiés à partir des
sommets conservés, …), renvoient la forme typée ; la 1.x renvoyait la forme GeoJSON. Les coordonnées ne changent
pas : seul le genre de géométrie passe d'un champ au type de la valeur :

```sh
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_point(-71.2, 46.8)"
```
```
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

Toutes les fonctions acceptent ce résultat tel quel. Quand le GeoJSON doit quitter SuperDB (pour une carte, une page
Web, un fichier `.geojson`), appelez `geo_untyped` à cette frontière, ou écrivez-le avec `st_asgeojson` :

```sh
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -j -c "values geo_untyped(st_point(-71.2, 46.8))"
```
```
{"type":"Point","coordinates":[-71.2,46.8]}
```

Une application qui a besoin partout des sorties de la 1.x, par exemple un service public dont les clients lisent
du GeoJSON, peut les conserver en remplaçant deux définitions de `geo-types.spq` dans sa propre copie de la
bibliothèque :

```
fn _gt_build(gbk, gbc): ( _gt_build_j(gbk, gbc) )
fn _gt_emit(gem): ( _gt_emit_j(gem) )
```

Tous les constructeurs passent par l'une de ces deux définitions : le remplacement restitue donc la forme GeoJSON,
octet pour octet, et les exemples du livre passent avec lui sans aucun changement par rapport à la 1.x. Les
fonctions qui prennent une géométrie renvoient toujours la forme de leur argument.

## Limites conservées de la 1.x {#limits-kept-from-1x}

* `st_srid` et `st_setsrid` ne vérifient pas leur argument : une valeur qui n'est pas une géométrie produit un
  résultat, et non une erreur, comme dans la 1.x.
* `geo-subdivide.sh` échoue après 30 découpes sur un carré troué, comme dans la 1.x.
* `geo-overlay.sh difference` écarte un polygone non valide (un nœud papillon) dont le résultat sort vide, comme
  dans la 1.x : exécutez `geo-makevalid.sh` avant la superposition spatiale.