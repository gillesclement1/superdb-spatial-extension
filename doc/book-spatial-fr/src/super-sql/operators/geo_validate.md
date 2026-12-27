# geo_validate {#geo_validate}

*Opérateur*

validité des polygones d'une couche, avec la raison, et simplicité

## Synopsis {#synopsis}

```
geo_prepare_valid
geo_valid_pairs <layer>, <lo>, <hi>
geo_validate <layer>
```
```
geo_prepare_valid  entrée: {layer: string, fid: int64, geometry: MultiPolygon}
geo_valid_pairs    sortie: lignes à charger dans geo_vpairs (polygones lo <= fid < hi)
geo_validate       sortie: {fid: int64, valid: bool, reason: string, simple: bool, rep: int64}
```

Bibliothèque : `geo-rel.spq`, `geo-valid.spq`.  Équivalents dans PostGIS : `ST_IsValid(geom)`, `ST_IsValidReason(geom)`,
`ST_IsSimple(geom)`.

## Description {#description}

`geo_validate <layer>` vérifie chaque polygone d'une couche selon les règles de l'OGC, et donne la raison de la
première règle enfreinte, dans le libellé de GEOS (comme `ST_IsValidReason`) :

| `reason` | Règle enfreinte |
|---|---|
| `Valid Geometry` | aucune |
| `Ring is not closed` | la première et la dernière position d'un anneau diffèrent |
| `Too few points in geometry component` | un anneau a moins de 3 arêtes distinctes une fois les points répétés retirés |
| `Self-intersection` | deux arêtes se croisent, ou se chevauchent sur une longueur, ou une arête revient sur la précédente (une pointe) |
| `Ring Self-intersection` | un anneau se touche lui-même en un point |
| `Hole lies outside shell` | un trou n'est pas à l'intérieur de son anneau extérieur |
| `Holes are nested` | un trou est à l'intérieur d'un autre trou du même polygone |
| `Nested shells` | un polygone d'un MultiPolygon est à l'intérieur d'un autre |
| `Interior is disconnected` | les anneaux d'un polygone se touchent de façon à former un cycle |

Comme dans l'OGC et GEOS, ces cas sont permis : des points consécutifs répétés (comptés dans `rep`), un trou qui
touche l'anneau extérieur ou un autre trou en un point, des polygones d'un MultiPolygon qui se touchent en des points,
toute orientation d'anneau.  `simple` correspond à `ST_IsSimple` : aucun anneau ne se touche ni ne se croise lui-même,
et aucun n'a trop peu de points.

Les étapes, chacune une requête :
1. `geo_prepare_valid` charge les tables `geo_vrings`, `geo_vedges`, `geo_vcells`, `geo_vbands` (et les pointes
   dans `geo_vpairs`), au besoin par lots de `fid` (moins de 2^20 anneaux par lot) ;
2. `geo_valid_pairs <layer>, <lo>, <hi>` trouve les contacts entre les arêtes des polygones `lo <= fid < hi` ;
   chargez-les dans `geo_vpairs`, par lots aussi ;
3. `geo_validate <layer>` donne une ligne par polygone.

Différences avec PostGIS :
- chaque test est exact sur les coordonnées arrondies à 1e-7 degré : l'arrondi peut fusionner deux positions
  distantes de moins d'environ 1 cm, que GEOS garde séparées.  Les coordonnées doivent être en longitude et latitude :
  `geo_prepare_valid` refuse un polygone en coordonnées projetées avec une erreur qui le nomme (voir
  [geo_prepare](geo_prepare.md)) ;
- quand plusieurs règles sont enfreintes, la raison est la plus grave dans l'ordre fixe du tableau, alors que GEOS
  donne la première qu'il rencontre ;
- l'inclusion d'un anneau dans un autre est tranchée par le premier de 6 points d'essai (3 positions, 3 milieux
  d'arêtes) qui n'est pas sur l'autre anneau.  Quand les 6 s'y trouvent, le cas est indéterminé et résolu sans
  erreur : un trou compte comme à l'intérieur de son anneau extérieur, et un anneau comme hors d'un autre.

## Exemples {#examples}

---

Un carré valide, un nœud papillon, un carré dont le trou est à l'extérieur, et un anneau qui n'est pas fermé :

```mdtest-input p.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,2],[2,0],[0,2],[0,0]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]],[[3,3],[4,3],[4,4],[3,4],[3,3]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2]]]]}}
```

```mdtest-command dir=lib
I="-I geo-rel.spq -I geo-valid.spq"
super db init -q ~/lake
for t in "fid geo_vrings" "fid geo_vedges" "key geo_vcells" "key geo_vbands" "fid geo_vpairs" "fid p"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use p ~/p.json
super db -attach ~/lake $I -o /dev/null -c "from p | values {layer:'p', fid, geometry} | geo_prepare_valid"
super db -attach ~/lake $I -o /dev/null -c "geo_valid_pairs 'p', 0, 5 | load geo_vpairs"
super db -attach ~/lake $I -s -c "geo_validate 'p' | sort fid"
```
```mdtest-output
{fid:1,valid:true,reason:"Valid Geometry",simple:true,rep:0}
{fid:2,valid:false,reason:"Self-intersection",simple:false,rep:0}
{fid:3,valid:false,reason:"Hole lies outside shell",simple:true,rep:0}
{fid:4,valid:false,reason:"Ring is not closed",simple:true,rep:0}
```

Les deux arêtes du nœud papillon se croisent en (1 ; 1), qui n'est pas un sommet : une auto-intersection ; il n'est
donc pas simple non plus.  L'anneau ouvert du fid 4 est invalide, mais reste simple : la simplicité porte sur les
croisements et le nombre de points, pas sur la fermeture.

---

SQL : seulement les polygones invalides.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -I geo-valid.spq -s -c "
  SELECT fid, reason FROM (geo_validate 'p') WHERE NOT valid ORDER BY fid"
```
```mdtest-output
{fid:2,reason:"Self-intersection"}
{fid:3,reason:"Hole lies outside shell"}
{fid:4,reason:"Ring is not closed"}
```

## Voir aussi {#see-also}

- PostGIS [ST_IsValid](https://postgis.net/docs/ST_IsValid.html), [ST_IsValidReason](https://postgis.net/docs/ST_IsValidReason.html),
  [ST_IsSimple](https://postgis.net/docs/ST_IsSimple.html)
- [geo_prepare](geo_prepare.md)
