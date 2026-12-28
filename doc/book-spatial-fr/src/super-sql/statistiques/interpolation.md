# Interpolation {#interpolation}

Une valeur estimée en tout lieu, à partir de mesures prises aux points environnants.

**La question.** Les stations météorologiques mesurent la température en quelques centaines de points. Quelle
température fait-il ici, où personne ne l'a mesurée ? Chaque méthode répond en posant une hypothèse sur la façon dont
la valeur varie entre les points :

| Méthode | Intuition | Quand l'employer |
|---|---|---|
| pondération par l'inverse de la distance ([geo_idw](../operators/geo_idw.md)) | une moyenne pondérée des mesures voisines, où les plus proches pèsent le plus | une première estimation, sans modèle à ajuster ; elle ne dépasse jamais la mesure la plus élevée ni la plus basse |
| krigeage ([geo_krige_points](../operators/geo_krige.md)) | des poids choisis selon la rapidité avec laquelle les valeurs divergent quand la distance augmente (le [variogramme](../operators/geo_variogram.md)) | quand on peut modéliser cet écart ; chaque estimation s'accompagne d'une incertitude |
| spline de plaque mince ([geo_tps_points](../operators/geo_tps.md)) | la surface la plus lisse qui passe par les mesures, ou près d'elles | un champ lisse, comme une température ou une altitude |

Les trois méthodes sont fiables entre les points, mais peu fiables loin d'eux : une estimation dans une zone sans
station reste une extrapolation, malgré la précision qu'elle semble afficher. Les validations croisées
([geo_krige_cv, geo_idw_cv](../operators/geo_krige.md)) retirent tour à tour chaque point et comparent son estimation
à sa mesure ; c'est ainsi qu'on choisit la méthode la mieux adaptée à un ensemble de points donné. Sur les moyennes de
juillet 2026 des 25 stations situées à moins de 160 km de Montréal, la racine de l'erreur quadratique moyenne de la
validation croisée atteint 0,89 °C pour la pondération par l'inverse de la distance, et 0,84 °C pour le krigeage
([geo_krige](../operators/geo_krige.md#common-uses)).

| Entrée | Genre | Questions traitées | R |
|---|---|---|---|
| [geo_idw](../operators/geo_idw.md) | opérateur | une valeur en tout lieu, estimée à partir des points environnants | `gstat::idw` |
| [geo_variogram, geo_variogram_fit](../operators/geo_variogram.md) | opérateurs | le semi-variogramme et son modèle | `gstat::variogram`, `fit.variogram` |
| [geo_krige_points, geo_krige_cv, geo_idw_cv](../operators/geo_krige.md) | opérateurs | une valeur en tout lieu, estimée à partir du variogramme, son degré de certitude, et la méthode qui se trompe le moins | `gstat::krige`, `krige.cv` |
| [geo_tps_points](../operators/geo_tps.md) | opérateur | une surface lisse qui passe par les points, ou près d'eux (spline de plaque mince) | `fields::Tps` |
