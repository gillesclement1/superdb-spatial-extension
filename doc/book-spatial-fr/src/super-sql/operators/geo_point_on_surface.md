# geo_point_on_surface {#geo_point_on_surface}

*Opérateur*

un point à l'intérieur de chaque polygone, pour une étiquette ou un marqueur

## Synopsis {#synopsis}

```
geo_point_on_surface
```
```
entrée:  {pid: any, geometry: Polygon | MultiPolygon}
sortie:  {pid: any, x: float64, y: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`).  Équivalent dans PostGIS : `ST_PointOnSurface(geom)`.

## Description {#description}

L'opérateur `geo_point_on_surface` donne, pour chaque polygone, un point situé à l'intérieur, ce que le centroïde ne
garantit pas (le centroïde d'un croissant est à l'extérieur).  Il est calculé opération pour opération comme
`InteriorPointArea` de GEOS, ce que rend PostGIS :
- pour chaque polygone, la ligne de balayage est la droite horizontale à mi-chemin entre les deux latitudes de sommets
  les plus proches du centre de sa boîte ;
- le point est le milieu de la plus large section intérieure de cette ligne ;
- pour un multipolygone, le premier polygone qui a la plus large section l'emporte.

Une géométrie null ou vide ne donne aucune ligne ; un polygone que la ligne de balayage ne croise pas donne son premier
sommet.  Une valeur qui n'est pas une géométrie valide donne la ligne `{pid, x, y}` avec l'erreur de `geo_typed`,
`{message, on}`, dans `x` et `y`, et un autre genre, l'erreur « geo_point_on_surface: a Polygon or a MultiPolygon is
expected » (2.0 ; la 1.x donnait `{x: null, y: null}` pour une ligne ou un polygone vide, et laissait tomber un
polygone invalide).  Chaque géométrie est calculée par une fonction de sa ligne (sans jointure) ; les lignes se
répartissent donc entre les fils d'exécution.

Différences avec PostGIS : un opérateur sur un flux de lignes, pas une fonction scalaire ; joignez de nouveau sur `pid`
pour garder les autres champs.  Les résultats sont ceux de GEOS (même ligne de balayage, même section).

## Exemples {#examples}

---

Un polygone en forme de U, dont le centroïde se trouve dans l'échancrure :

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

Le centroïde (1,5 ; 1,36) tombe dans l'échancrure, hors du polygone ; le point sur la surface (0,5 ; 2) est à
l'intérieur.

La ligne de balayage est y = 2, à mi-chemin entre les latitudes de sommets 1 et 3, de part et d'autre du centre de la
boîte (1,5) ; elle croise les deux branches en sections de largeur 1 et, entre sections égales, la plus à gauche
l'emporte.  Seule l'appartenance à l'intérieur est garantie, pas une distance à la frontière : là où la plus large
section est étroite, le point se trouve près d'une arête.

---

SQL :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "SELECT pid, x, y FROM (FROM '$HOME/u.json' | geo_point_on_surface)"
```
```mdtest-output
{pid:1,x:0.5,y:2.}
```

## Voir aussi {#see-also}

- PostGIS [ST_PointOnSurface](https://postgis.net/docs/ST_PointOnSurface.html)
- [st_centroid](../functions/st_centroid.md)
