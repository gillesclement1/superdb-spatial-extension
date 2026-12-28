# geo_point_on_surface {#geo_point_on_surface}

*Opérateur*

Place un point à l'intérieur de chaque polygone, pour une étiquette ou un marqueur

## Synopsis {#synopsis}

```
geo_point_on_surface
```
```
entrée:  {pid: any, geometry: Polygon | MultiPolygon}
sortie:  {pid: any, x: float64, y: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalent PostGIS : `ST_PointOnSurface(geom)`.

## Description {#description}

L'opérateur `geo_point_on_surface` renvoie, pour chaque polygone, un point situé à l'intérieur. Le centroïde n'offre
pas cette garantie : celui d'un croissant tombe à l'extérieur. L'opérateur reproduit, opération par opération,
l'algorithme `InteriorPointArea` de GEOS, celui qu'emploie PostGIS :
- pour chaque polygone, la ligne de balayage est la droite horizontale située à mi-chemin entre les deux latitudes de
  sommets les plus proches du centre de sa boîte ;
- le point est le milieu de la plus large section intérieure de cette ligne ;
- dans un multipolygone, le premier polygone qui offre la plus large section l'emporte.

Une géométrie null ou vide ne produit aucune ligne. Un polygone que la ligne de balayage ne croise pas renvoie son
premier sommet. Une valeur qui n'est pas une géométrie valide produit la ligne `{pid, x, y}`, avec dans `x` et `y`
l'erreur de `geo_typed`, `{message, on}`. Une géométrie d'un autre genre produit l'erreur « geo_point_on_surface : a
Polygon or a MultiPolygon is expected » (depuis la 2.0 ; la 1.x renvoyait `{x: null, y: null}` pour une ligne ou un
polygone vide, et écartait un polygone non valide). Une fonction calcule chaque géométrie à partir de sa seule ligne,
sans jointure : les lignes se répartissent donc entre les fils d'exécution.

Différences avec PostGIS : `geo_point_on_surface` est un opérateur qui traite un flux de lignes, et non une fonction
scalaire ; pour garder les autres champs, joignez de nouveau la sortie sur `pid`. Les résultats sont identiques à
ceux de GEOS (même ligne de balayage, même section).

## Exemples {#examples}

---

Prenons un polygone en forme de U, dont le centroïde tombe dans l'échancrure :

```mdtest-input u.json
{"pid":1,"geometry":{"type":"Polygon","coordinates":[[[0.0,0.0],[3.0,0.0],[3.0,3.0],[2.0,3.0],[2.0,1.0],[1.0,1.0],[1.0,3.0],[0.0,3.0],[0.0,0.0]]]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/u.json'
  | fork (geo_point_on_surface | values {what:'point on surface', p:[x, y]})
         (values {what:'centroid', p:st_centroid(geometry).coordinates})
  | sort what"
```
```mdtest-output
{what:"centroid",p:[1.5,1.3571428571428572]}
{what:"point on surface",p:[0.5,2.]}
```

Le centroïde (1,5 ; 1,36) tombe dans l'échancrure, hors du polygone, alors que le point sur la surface (0,5 ; 2) se
trouve à l'intérieur.

La ligne de balayage est y = 2, à mi-chemin entre les latitudes de sommets 1 et 3, situées de part et d'autre du
centre de la boîte (1,5). Elle croise les deux branches en deux sections de largeur 1 ; entre sections égales, la
plus à gauche l'emporte. L'opérateur garantit seulement que le point est à l'intérieur, et non qu'il est éloigné de
la frontière : là où la plus large section est étroite, le point se trouve près d'une arête.

---

En SQL, placez l'opérateur dans une sous-requête :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "SELECT pid, x, y FROM (FROM '$HOME/u.json' | geo_point_on_surface)"
```
```mdtest-output
{pid:1,x:0.5,y:2.}
```

## Voir aussi {#see-also}

- PostGIS [ST_PointOnSurface](https://postgis.net/docs/ST_PointOnSurface.html)
- [st_centroid](../functions/st_centroid.md)
