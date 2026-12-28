# geo_norm_sf, geo_norm_cdf, geo_norm_p2 {#geo_norm_sf-geo_norm_cdf-geo_norm_p2}

*Fonctions*

La loi normale centrée réduite, pour les valeurs p

## Synopsis {#synopsis}

```
geo_norm_cdf(x float64) -> float64     P(Z <= x)
geo_norm_sf(x float64) -> float64      P(Z > x)
geo_norm_p2(z float64) -> float64      2 P(Z > |z|), la valeur p bilatérale de z
```

Bibliothèque : `geo-stats.spq` (avec `geo-types.spq`). Équivalents dans R : `pnorm(x)`, `pnorm(x, lower.tail = FALSE)`,
`2 * pnorm(abs(z), lower.tail = FALSE)`. SuperDB n'offre pas de fonction `erf`.

## Description {#description}

Ces fonctions reposent sur les approximations rationnelles de W. J. Cody (1969), avec les coefficients et les trois
intervalles de `pnorm` dans R (`nmath/pnorm.c`). Sur les valeurs testées, elles donnent les mêmes résultats que R au
dernier bit près, avec une erreur relative voisine de 1e-16, même loin dans les queues de la distribution :
`geo_norm_sf(30)` vaut 4,9e-198, là où `1 - geo_norm_cdf(30)` donnerait 0. Au-delà de 38,47, le résultat vaut 0.

Une valeur null donne null et NaN donne NaN, quelle que soit la compilation. Depuis super #7687, SuperDB considère
NaN comme égal à lui-même et le classe au-dessus des nombres, comme Postgres ; la détection de NaN ne repose donc pas
sur le seul test `x != x`. Les
méthodes de la [Statistique spatiale](../statistiques/intro.md) s'en servent pour calculer leurs valeurs p.

## Exemples {#examples}

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values geo_norm_cdf(1.96), geo_norm_sf(1.96), geo_norm_p2(-1.96), geo_norm_sf(30.0)"
```
```mdtest-output
0.9750021048517796
0.024997895148220428
0.049995790296440856
4.906713927148187e-198
```

### Usages courants {#common-uses}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**La valeur p d'un point chaud.** Gi* a attribué à Sainte-Marie une cote z de 3,65
([geo_gi](../operators/geo_gi.md#common-uses)). Voici sa valeur p bilatérale, puis la valeur p unilatérale associée
à l'hypothèse « plus chaud que ne le voudrait le hasard » :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values {p_two_sided:geo_norm_p2(3.65), p_hot:geo_norm_sf(3.65)}"
```
```mdtest-output
{p_two_sided:0.0002622403088409693,p_hot:0.00013112015442048465}
```

---

**Vérification des seuils de z d'une carte** : la proportion d'une loi normale située sous chaque niveau de confiance
d'une carte de points chauds :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values [1.65, 1.96, 2.58] | unnest this | values {z:this, below:round(geo_norm_cdf(this) * 1000) / 1000}"
```
```mdtest-output
{z:1.65,below:0.951}
{z:1.96,below:0.975}
{z:2.58,below:0.995}
```

## La loi du khi-deux {#the-chi-squared-distribution}

```
geo_chisq_cdf(x float64, df float64) -> float64     P(X <= x), X suit une loi du khi-deux à df degrés de liberté
geo_chisq_sf(x float64, df float64) -> float64      P(X > x)
```

Équivalents dans R : `pchisq(x, df)` et `pchisq(x, df, lower.tail = FALSE)`. Les fonctions calculent la fonction
gamma incomplète régularisée `P(df / 2, x / 2)` : par sa série sous `df / 2 + 1`, par la fraction continue de Lentz
au-dessus (Numerical Recipes, 3e éd., 6.2), et ln Γ par la méthode de Lanczos (6.1). Elles calculent directement la
plus petite des deux queues, de sorte qu'une valeur p très faible conserve toute sa précision.

Au-delà de 400 degrés de liberté, près de la moyenne (`x` à moins de 40 % de `df`), la série et la fraction exigeraient
des dizaines de milliers de termes. Les fonctions emploient alors le développement asymptotique uniforme de Temme
(DiDonato et Morris 1986, avec les coefficients de Boost.Math). Elles ont été comparées à R sur 377 points, avec 29
valeurs de `df` de 0,5 à 10 000 000 et des queues de 1e-100 à 1 - 1e-10 (`validation/geostat/chisq-grid.R`) : l'erreur
relative sur la plus petite queue reste sous 1,2e-12, et l'erreur absolue sous 3e-15. Le résultat est null pour un
argument null, ou pour un `df` infini ou inférieur ou égal à 0 ; il vaut 1 (sf) ou 0 (cdf) quand x est inférieur ou égal
à 0. L'opérateur [geo_quadrat_test](../operators/geo_quadrat_test.md) les emploie.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values geo_chisq_sf(3.841458820694124, 1), geo_chisq_cdf(0.6, 2), geo_chisq_sf(50.0, 3)"
```
```mdtest-output
0.05000000000000009
0.25918177931828207
7.989179244951469e-11
```

`3.84` est le quantile à 95 % pour un degré de liberté ; avec deux degrés, `P(X <= x) = 1 - exp(-x / 2)`.

### Usages courants {#common-uses-1}

*Performances à grande échelle : [Statistique spatiale](../../benchmarks.md#statistics) dans les Bancs d'essai.*

**La valeur p d'un comptage par quadrats.** Dans 6 tuiles, 20 terrains contaminés ont donné X² = 27,1 avec 5 degrés
de liberté ([geo_quadrat_test](../operators/geo_quadrat_test.md#common-uses)) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-knn.spq -I geo-stats.spq -s -c "values round(geo_chisq_sf(27.1, 5) * 1e5) / 1e5"
```
```mdtest-output
5e-05
```

Le résultat est nettement inférieur à 0,05 : l'hypothèse d'une répartition uniforme des terrains est donc rejetée.
