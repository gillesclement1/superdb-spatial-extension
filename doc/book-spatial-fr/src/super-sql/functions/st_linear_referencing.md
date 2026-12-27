# st_* référencement linéaire {#st_-linear-referencing}

*Fonctions*

points et parties d'une ligne, par fraction de sa longueur

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq).  Les exemples
s'exécutent dans le dossier `lib/`.

Les fractions portent sur la longueur géodésique sur l'ellipsoïde WGS 84 (`st_length`), comme PostGIS 3.4 sur
`geography` ; un point à l'intérieur d'une arête se trouve sur la géodésique entre ses extrémités.  `LineString`
seulement.  La position est trouvée par bissection sur des sommes partielles (une requête SuperSQL n'a pas de somme
cumulative) : une ligne de n positions coûte O(n).  Sur des coordonnées projetées (une coordonnée de la ligne au-delà de
360 en valeur absolue, voir [Mesures](st_measures.md)), les fractions portent sur la longueur planaire et un point à
l'intérieur d'une arête se trouve sur le segment, comme PostGIS sur `geometry`.

Performance : chaque appel mesure chaque arête de la ligne avec la formule de Vincenty.  Cela convient pour quelques lignes
ou quelques milliers de lignes de données, mais c'est lent sur des couches entières ([Bancs d'essai](../../benchmarks.md#transformations)).

| Fonction | Renvoie |
|---|---|
| [`st_lineinterpolatepoint`](#st_lineinterpolatepoint) | Point |
| [`st_linesubstring`](#st_linesubstring) | LineString |

## st_lineinterpolatepoint {#st_lineinterpolatepoint}

```
st_lineinterpolatepoint(line LineString, f float64) -> Point
```

PostGIS : `ST_LineInterpolatePoint(geography, fraction)`.

Le point situé à la fraction `f` (de 0 à 1) de la longueur de la ligne.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_lineinterpolatepoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.25), st_lineinterpolatepoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.5)"
```
```mdtest-output
{type:"Point",coordinates:[-71.27501158976295,46.82500278498426]}
{type:"Point",coordinates:[-71.25,46.85]}
```

### Usages courants {#common-uses}

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Des repères à chaque quart d'une piste cyclable** (tracée à peu près le long de la rive), pour la carte :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values [0.25, 0.5, 0.75] | unnest this | values {f:this, p:st_astext(st_lineinterpolatepoint({type:'LineString',coordinates:[[-71.25,46.80],[-71.23,46.81],[-71.21,46.81],[-71.19,46.82]]}, this))}"
```
```mdtest-output
{f:0.25,p:"POINT(-71.23595981406027 46.807020847958)"}
{f:0.5,p:"POINT(-71.22000149068045 46.81000043683644)"}
{f:0.75,p:"POINT(-71.20404342860255 46.81297904063641)"}
```

## st_linesubstring {#st_linesubstring}

```
st_linesubstring(line LineString, from float64, to float64) -> LineString | Point
```

PostGIS : `ST_LineSubstring(geography, from, to)`.

La partie de la ligne comprise entre deux fractions de sa longueur ; un `Point` quand elles sont égales.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_linesubstring({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.25, 0.75)"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.27501158976295,46.82500278498426],[-71.25,46.85],[-71.22498841023705,46.82500278498426]]}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values round(st_length(st_linesubstring({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.25, 0.75)) / st_length({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}) * 1000.0) / 1000.0"
```
```mdtest-output
0.5
```

### Usages courants {#common-uses-1}

*La vitesse à grande échelle : [Transformations](../../benchmarks.md#transformations) dans les Bancs d'essai.*

**Le tronçon de la piste entre 20 % et 40 % de sa longueur**, par exemple une section fermée pour des travaux, et sa
longueur :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_linesubstring({type:'LineString',coordinates:[[-71.25,46.80],[-71.23,46.81],[-71.21,46.81],[-71.19,46.82]]}, 0.2, 0.4) | values {line:st_astext(this), m:round(st_length(this))}"
```
```mdtest-output
{line:"LINESTRING(-71.23876814350234 46.805616816847085,-71.23 46.81,-71.2269497722913 46.81000022584734)",m:1061.}
```
