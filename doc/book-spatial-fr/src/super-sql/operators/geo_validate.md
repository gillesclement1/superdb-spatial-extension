# spatial.validate {#spatialvalidate}

*Opérateur*

Vérifie la validité des polygones d'une couche, en indiquant le motif de non-validité, ainsi que leur simplicité

## Synopsis {#synopsis}

```
spatial.prepare_valid
spatial.valid_pairs <layer>, <lo>, <hi>
spatial.validate <layer>
```
```
spatial.prepare_valid  entrée: {layer: string, fid: int64, geometry: MultiPolygon}
spatial.valid_pairs    sortie: lignes à charger dans geo_vpairs (polygones lo <= fid < hi)
spatial.validate       sortie: {fid: int64, valid: bool, reason: string, simple: bool, rep: int64}
```

Bibliothèque : `geo-rel.spq`, `geo-valid.spq`. Équivalents PostGIS : `ST_IsValid(geom)`, `ST_IsValidReason(geom)`,
`ST_IsSimple(geom)`.

## Description {#description}

`spatial.validate <layer>` vérifie chaque polygone d'une couche selon les règles de l'OGC. Comme `ST_IsValidReason`, il
renvoie le motif de la première règle enfreinte, avec le libellé de GEOS :

| `reason` | Règle enfreinte |
|---|---|
| `Valid Geometry` | aucune |
| `Ring is not closed` | la première et la dernière position d'un anneau diffèrent |
| `Too few points in geometry component` | un anneau compte moins de 3 arêtes distinctes, une fois les points répétés retirés |
| `Self-intersection` | deux arêtes se croisent ou se superposent le long d'un segment, ou une arête revient sur la précédente (une pointe) |
| `Ring Self-intersection` | un anneau se touche lui-même en un point |
| `Hole lies outside shell` | un trou se trouve hors de son anneau extérieur |
| `Holes are nested` | un trou se trouve à l'intérieur d'un autre trou du même polygone |
| `Nested shells` | un polygone d'un MultiPolygon se trouve à l'intérieur d'un autre |
| `Interior is disconnected` | les anneaux d'un polygone se touchent de façon à former un cycle |

Comme dans l'OGC et GEOS, les cas suivants sont admis : des points consécutifs répétés (comptés dans `rep`), un trou
qui touche l'anneau extérieur ou un autre trou en un point, des polygones d'un MultiPolygon qui se touchent en des
points, et toute orientation d'anneau. `simple` correspond à `ST_IsSimple` : aucun anneau ne se touche ni ne se
croise lui-même, et aucun ne compte trop peu de points.

La vérification s'effectue en trois étapes, chacune constituée d'une requête :
1. `spatial.prepare_valid` charge les tables `geo_vrings`, `geo_vedges`, `geo_vcells` et `geo_vbands` (et les pointes
   dans `geo_vpairs`), au besoin par lots de `fid` (moins de 2^20 anneaux par lot) ;
2. `spatial.valid_pairs <layer>, <lo>, <hi>` recherche les contacts entre les arêtes des polygones `lo <= fid < hi` ;
   chargez-les dans `geo_vpairs`, par lots eux aussi ;
3. `spatial.validate <layer>` produit une ligne par polygone.

Différences avec PostGIS :
- chaque test est exact sur les coordonnées arrondies à 1e-7 degré. L'arrondi peut donc fusionner deux positions
  distantes de moins d'environ 1 cm, que GEOS conserve séparées. Les coordonnées doivent être des longitudes et des
  latitudes : `spatial.prepare_valid` refuse un polygone en coordonnées projetées, avec une erreur qui le désigne (voir
  [spatial.prepare](geo_prepare.md)) ;
- lorsque plusieurs règles sont enfreintes, la raison renvoyée est la plus grave selon l'ordre fixe du tableau, alors
  que GEOS renvoie la première qu'il rencontre ;
- pour déterminer si un anneau est inclus dans un autre, l'opérateur retient le premier des 6 points d'essai (3
  positions, 3 milieux d'arêtes) qui n'est pas situé sur l'autre anneau. Si les 6 s'y trouvent, le cas est indéterminé
  et se résout sans erreur : un trou est réputé à l'intérieur de son anneau extérieur, et un anneau, hors d'un autre.

## Exemples {#examples}

---

Considérons un carré valide, un polygone en nœud papillon, un carré dont le trou se trouve à l'extérieur, et un
anneau non fermé :

```mdtest-input p.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,2],[2,0],[0,2],[0,0]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]],[[3,3],[4,3],[4,4],[3,4],[3,3]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2]]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_vrings" "fid geo_vedges" "key geo_vcells" "key geo_vbands" "fid geo_vpairs" "fid p"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use p ~/p.json
super db -attach ~/lake -o /dev/null -c "import spatial from p | values {layer:'p', fid, geometry} | spatial.prepare_valid"
super db -attach ~/lake -o /dev/null -c "import spatial spatial.valid_pairs 'p', 0, 5 | load geo_vpairs"
super db -attach ~/lake -s -c "import spatial spatial.validate 'p' | sort fid"
```
```mdtest-output
{fid:1,valid:true,reason:"Valid Geometry",simple:true,rep:0}
{fid:2,valid:false,reason:"Self-intersection",simple:false,rep:0}
{fid:3,valid:false,reason:"Hole lies outside shell",simple:true,rep:0}
{fid:4,valid:false,reason:"Ring is not closed",simple:true,rep:0}
```

Les deux arêtes du nœud papillon se croisent en (1 ; 1), qui n'est pas un sommet : c'est une auto-intersection, et
le polygone n'est donc pas simple non plus. L'anneau ouvert du fid 4 est non valide, mais il reste simple : la
simplicité porte sur les croisements et le nombre de points, et non sur la fermeture.

---

En SQL, ne conservons que les polygones non valides :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT fid, reason FROM (spatial.validate 'p') WHERE NOT valid ORDER BY fid"
```
```mdtest-output
{fid:2,reason:"Self-intersection"}
{fid:3,reason:"Hole lies outside shell"}
{fid:4,reason:"Ring is not closed"}
```

## Voir aussi {#see-also}

- PostGIS [ST_IsValid](https://postgis.net/docs/ST_IsValid.html), [ST_IsValidReason](https://postgis.net/docs/ST_IsValidReason.html),
  [ST_IsSimple](https://postgis.net/docs/ST_IsSimple.html)
- [spatial.prepare](geo_prepare.md)
