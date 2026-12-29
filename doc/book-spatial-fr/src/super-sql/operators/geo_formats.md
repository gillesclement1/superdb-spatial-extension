# spatial.asmvt, spatial.asflatgeobuf, spatial.fromflatgeobuf {#spatialasmvt-spatialasflatgeobuf-spatialfromflatgeobuf}

*Opérateurs*

Écrivent des tuiles vectorielles et des fichiers FlatGeobuf, et lisent les fichiers FlatGeobuf

## Synopsis {#synopsis}

```
spatial.asmvt NAME, EXTENT, GEOM          entrée: lignes {GEOM, autres champs}     sortie: {mvt: bytes}
spatial.asflatgeobuf NAME, GEOM           entrée: lignes {GEOM, autres champs}     sortie: {fgb: bytes}
spatial.fromflatgeobuf FIELD              entrée: lignes {FIELD: bytes}            sortie: une ligne par entité {champs, geometry}
```

Bibliothèque : `geo-formats.spq` (avec `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` et `st-extra.spq`).
`GEOM` et `FIELD` sont des noms de champs, donnés sous forme de chaînes. Équivalents PostGIS : les agrégats
`ST_AsMVT(row, name, extent, geom_name)` et `ST_AsFlatGeobuf(row, false, geom_name)`, ainsi que `ST_FromFlatGeobuf`.
Pour écrire les octets dans un fichier, `values hex(mvt)` donne leurs chiffres hexadécimaux.

## spatial.asmvt {#spatialasmvt}

*Opérateur*

Réunit toutes les lignes dans une seule couche `NAME` d'une tuile vectorielle Mapbox (spécification 2.1). La
géométrie, dans `GEOM`, provient de [spatial.asmvtgeom](../functions/st_binary.md#spatialasmvtgeom) ; l'opérateur écarte les
lignes où elle vaut `null`. Chaque autre champ de premier niveau devient une propriété de type string, float64, int64
ou bool, sans les valeurs `null`. Pour obtenir une tuile de plusieurs couches, concaténez les octets de chaque
couche. Les tuiles ne sont pas compressées. Relue par GDAL, la tuile donne les mêmes entités, propriétés et positions.

```mdtest-command dir=lib
super -s -c "import spatial values {name:'Québec', geom:spatial.asmvtgeom(spatial.point(-71.2, 46.8), spatial.tileenvelope(10, 309, 361), 4096, 256)} | spatial.asmvt 'places', 4096, 'geom'"
```
```mdtest-output
{mvt:0x1a2c78020a06706c61636573120c120200001801220409b81e021a046e616d6522090a075175c3a9626563288020}
```

Une fois décodée, la tuile contient une entité ponctuelle dont la propriété `name` vaut « Québec », en (1948 ; 1)
sur la grille de 4096 ; GDAL la relit à environ (-71,19999 ; 46,80000). Les positions sont alignées sur cette grille :
au niveau de zoom 10, une unité vaut environ 9,6 mètres Web Mercator. La tuile conserve donc la position à ce pas
près, et non à la précision de l'entrée.

## spatial.asflatgeobuf {#spatialasflatgeobuf}

*Opérateur*

Réunit toutes les lignes dans un seul fichier FlatGeobuf (version 3), sans index spatial. La géométrie, dans
`GEOM`, s'écrit en longitude et en latitude EPSG:4326, en deux dimensions. Chaque autre champ de premier niveau dont
les valeurs sont des scalaires devient une colonne : int64 (Long), float64 (Double, aussi quand int64 et float64 se
mélangent), bool ou string ; tout autre scalaire s'écrit sous forme de texte. L'opérateur écarte les records et les
tableaux imbriqués. Nous l'avons comparé à GDAL, qui relit le fichier, sur 121 géométries des sept types, avec des
colonnes des quatre types : les géométries et les valeurs sont identiques.

Les FlatBuffers s'écrivent habituellement à partir de la fin du tampon. L'opérateur écrit au contraire chaque table
dans l'ordre croissant des adresses : d'abord sa vtable, puis un emplacement de 8 octets par champ, puis ses objets
enfants, chaque bloc étant aligné sur 8 octets.

## spatial.fromflatgeobuf {#spatialfromflatgeobuf}

*Opérateur*

Produit une ligne par entité du fichier FlatGeobuf contenu dans `FIELD` : les colonnes de l'entité deviennent des
champs (sans les valeurs `null`), auxquels s'ajoute `geometry`. L'opérateur lit tous les types de colonnes (de byte à
double ; string, JSON et date-heure sous forme de chaînes ; binaire sous forme de bytes). Il ignore l'index spatial,
s'il existe, et donne aux positions une troisième valeur quand le fichier a un Z. Il lit les positions telles
qu'elles sont écrites : il ne vérifie pas le SRC du fichier et ne reprojette rien. Les entités se suivent dans le
fichier, si bien que leur lecture exige un parcours séquentiel. L'opérateur accepte donc au plus 1 024 entités par
fichier et 64 propriétés par entité ; pour un fichier plus volumineux, employez `ogr2ogr -f GeoJSONSeq` et lisez le
résultat. Nous l'avons comparé à GDAL sur un fichier écrit par GDAL avec un index spatial (120 entités, huit
colonnes), et sur un fichier 3D : les entités sont identiques.

```mdtest-command dir=lib
super -s -c "import spatial values {name:'Québec', pop:549459, geometry:spatial.point(-71.2, 46.8)}, {name:'Lévis', pop:149683, geometry:spatial.point(-71.18, 46.75)} | spatial.asflatgeobuf 'places', 'geometry' | spatial.fromflatgeobuf 'fgb'"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{name:"Québec",pop:549459,geometry:{coordinates:[-71.2,46.8]}::spatial.Point}
{name:"Lévis",pop:149683,geometry:{coordinates:[-71.18,46.75]}::spatial.Point}
```

L'aller-retour redonne les lignes avec les mêmes valeurs et les mêmes types (`pop` reste int64, les accents sont
conservés) : l'écriture et la lecture concordent. L'aller-retour ne prouve toutefois pas que d'autres outils lisent le
fichier de la même façon ; c'est la comparaison avec GDAL, plus haut, qui le montre. De plus, ce que l'écriture
écarte n'est pas restauré : une altitude ou un champ imbriqué est perdu.

## Voir aussi {#see-also}

- [WKB, polylignes, tuiles vectorielles](../functions/st_binary.md)
- PostGIS [ST_AsMVT](https://postgis.net/docs/ST_AsMVT.html),
  [ST_AsFlatGeobuf](https://postgis.net/docs/ST_AsFlatGeobuf.html),
  [ST_FromFlatGeobuf](https://postgis.net/docs/ST_FromFlatGeobuf.html)
