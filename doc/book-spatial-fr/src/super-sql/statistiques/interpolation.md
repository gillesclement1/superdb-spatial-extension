# Interpolation {#interpolation}

Une valeur estimée en tout lieu, à partir de mesures prises aux points environnants.

**La question.** Les stations météorologiques mesurent la température en quelques centaines de points. Quelle est
la température en un lieu où elle n'a pas été mesurée ? Chaque méthode répond à cette question en posant une
hypothèse sur la variation de la valeur entre les points :

| Méthode | Principe | Usage indiqué |
|---|---|---|
| pondération par l'inverse de la distance ([spatial.idw](../operators/geo_idw.md)) | une moyenne pondérée des mesures voisines, où les plus proches pèsent le plus | une première estimation, sans modèle à ajuster ; elle ne dépasse jamais la mesure la plus élevée ni la plus basse |
| krigeage ([spatial.krige_points](../operators/geo_krige.md)) | des poids choisis selon la rapidité avec laquelle les valeurs divergent quand la distance augmente (le [variogramme](../operators/geo_variogram.md)) | lorsque cette variation peut être modélisée ; chaque estimation s'accompagne d'une incertitude |
| spline de plaque mince ([spatial.tps_points](../operators/geo_tps.md)) | la surface la plus lisse qui passe par les mesures, ou près d'elles | un champ lisse, comme une température ou une altitude |

Les trois méthodes sont fiables entre les points, mais peu fiables à distance de ceux-ci : une estimation dans une zone
sans station demeure une extrapolation, malgré la précision apparente du résultat. Les validations croisées
([spatial.krige_cv, spatial.idw_cv](../operators/geo_krige.md)) retirent tour à tour chaque point et comparent son estimation à
sa mesure ; cette comparaison permet de choisir la méthode la mieux adaptée à un ensemble de points donné. Sur les
moyennes de juillet 2026 des 25 stations situées à moins de 160 km de Montréal, la racine de l'erreur quadratique
moyenne de la validation croisée atteint 0,89 °C pour la pondération par l'inverse de la distance, et 0,84 °C pour le
krigeage ([geo_krige](../operators/geo_krige.md#common-uses)).

| Entrée | Genre | Questions traitées | R |
|---|---|---|---|
| [spatial.idw](../operators/geo_idw.md) | opérateur | une valeur en tout lieu, estimée à partir des points environnants | `gstat::idw` |
| [spatial.variogram, spatial.variogram_fit](../operators/geo_variogram.md) | opérateurs | le semi-variogramme et son modèle | `gstat::variogram`, `fit.variogram` |
| [spatial.krige_points, spatial.krige_cv, spatial.idw_cv](../operators/geo_krige.md) | opérateurs | une valeur en tout lieu, estimée à partir du variogramme, son incertitude, et la méthode dont l'erreur est la plus faible | `gstat::krige`, `krige.cv` |
| [spatial.tps_points](../operators/geo_tps.md) | opérateur | une surface lisse qui passe par les points, ou près d'eux (spline de plaque mince) | `fields::Tps` |
