# geo_makevalid {#geo_makevalid}

*Opération en plusieurs étapes (un script pilote)*

la réparation des polygones invalides, comme `ST_MakeValid` de PostGIS (sa méthode par défaut, « linework »)

## Synopsis {#synopsis}

```
sh scripts/geo-makevalid.sh INPUT OUTPUT
```
```
INPUT   {fid, geometry (Polygon ou MultiPolygon, degrés)}, tout format que super lit
OUTPUT  BSUP {fid, geometry: MultiPolygon, degrés, sur la grille de 1e-7 degré} ; une entité sans superficie n'a aucune ligne ;
        une géométrie null ou absente, non valide, ou d'un autre genre : {fid, geometry: l'erreur {message, on}}
        (2.0 ; la 1.x l'écartait)
```

Bibliothèque : `geo-repair.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` et `st-extra.spq`) et la
superposition (`geo-overlay.spq`, qu'exécute `geo-overlay.sh`). `$SUPER` désigne le binaire de SuperDB et `$GEO_LIB`
la bibliothèque ; `GEO_WORK=DIR` conserve les fichiers de travail.

## Description {#description}

La première étape est l'opérateur `geo_makevalid_segments` (lignes `{fid, geometry}` -> les segments de chaque
anneau). Pour une géométrie non valide, ou qui n'est ni un Polygon ni un MultiPolygon, il renvoie l'erreur
`{message, on}` à la place de la ligne ; une géométrie null ou vide ne produit aucune ligne. Le script pilote retire
au préalable les géométries null, non valides ou d'un autre genre, et rend chacune sous la forme
`{fid, geometry: the error}` (voir plus haut).

L'opération prend les anneaux de chaque entité tels quels, sans imposer d'orientation ni retirer d'anneau. Elle les
coupe là où ils se croisent, se touchent ou se chevauchent (par l'arrondi par alignement de la superposition), puis
garde les faces que les anneaux entourent un nombre impair de fois :

- un nœud papillon donne ses deux lobes ;
- un trou hors de son anneau extérieur devient un polygone distinct ;
- deux trous qui se chevauchent laissent leur partie commune remplie ;
- une pointe ou un anneau sans superficie disparaît ;
- deux parties d'un MultiPolygon qui se chevauchent laissent un trou à leur intersection (règle pair-impair), comme
  avec GEOS.

Un résultat valide n'a pas forcément la forme voulue : les parties d'un MultiPolygon qui se chevauchent perdent leur
superficie commune, qui devient un trou, et un trou situé hors de son anneau extérieur devient un polygone distinct.
Comparez donc les superficies avant et après la réparation. PostGIS garde aussi les parties réduites à des lignes ou
à des points (dans une GeometryCollection). L'extension, elle, ne conserve que les polygones, comme
`ST_CollectionExtract(ST_MakeValid(g), 3)`. Sur ces cas comme sur d'autres, les superficies obtenues sont
identiques à celles de GEOS.

---

Réparons un nœud papillon, un trou situé hors de son anneau extérieur et une pointe :

```mdtest-input invalid.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.01,0.01],[0.01,0],[0,0.01],[0,0]]]}}
{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.01,0],[0.01,0.01],[0,0.01],[0,0]],[[0.02,0.02],[0.03,0.02],[0.03,0.03],[0.02,0.03],[0.02,0.02]]]}}
{"fid":3,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.01,0],[0.01,0.01],[0.02,0.01],[0.01,0.01],[0,0.01],[0,0]]]}}
```

```mdtest-command dir=lib
sh ../scripts/geo-makevalid.sh ~/invalid.json ~/v.bsup 2> /dev/null
super -s -c "values {fid, polygons:len(geometry.coordinates), points:[unnest geometry.coordinates | values len(this[0])]}" ~/v.bsup
```
```mdtest-output
{fid:1,polygons:2,points:[4,4]}
{fid:2,polygons:2,points:[5,5]}
{fid:3,polygons:1,points:[5]}
```

`points` compte les positions de chaque anneau extérieur, y compris celle de fermeture : on obtient deux triangles,
deux carrés et un carré. Le croisement du nœud papillon, (0,005 ; 0,005), devient un sommet des deux triangles, comme
dans GEOS ; un croisement qui tombe entre deux points de la grille est arrondi à la grille de 1e-7 degré. La pointe
qui allait de (0,01 ; 0,01) à (0,02 ; 0,01) a disparu.

## Voir aussi {#see-also}

- [geo_validate](../operators/geo_validate.md), qui trouve les polygones invalides
- [geo_overlay](geo_overlay.md), dont l'opération reprend le découpage aux nœuds et le classement des faces
- [ST_MakeValid](https://postgis.net/docs/ST_MakeValid.html) de PostGIS
