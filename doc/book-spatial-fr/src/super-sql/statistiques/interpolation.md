# Interpolation {#interpolation}

Une valeur en tout lieu, tirée de mesures prises aux points qui l'entourent.

**La question.** Les stations météorologiques mesurent la température en quelques centaines de points ; quelle
est-elle ici, où rien n'a été mesuré? Chaque méthode répond par une hypothèse sur la façon dont la valeur varie entre
les points :

| Méthode | Intuition | Quand l'employer |
|---|---|---|
| pondération par l'inverse de la distance ([geo_idw](../operators/geo_idw.md)) | une moyenne pondérée des mesures voisines, d'autant plus lourde qu'elles sont proches | une première estimation, sans modèle à ajuster ; elle ne dépasse jamais la mesure la plus élevée ni la plus basse |
| krigeage ([geo_krige_points](../operators/geo_krige.md)) | des poids choisis selon la vitesse à laquelle les valeurs s'écartent avec la distance (le [variogramme](../operators/geo_variogram.md)) | quand cet écart peut être modélisé ; donne une incertitude avec chaque estimation |
| spline de plaque mince ([geo_tps_points](../operators/geo_tps.md)) | la surface la plus lisse qui passe par les mesures, ou près d'elles | un champ lisse, comme une température ou une altitude |

Les trois sont fiables entre les points et peu fiables loin d'eux : une estimation dans une zone sans station est
une extrapolation, quelle que soit la précision qu'elle semble avoir. Les validations croisées
([geo_krige_cv, geo_idw_cv](../operators/geo_krige.md)) retirent tour à tour chaque point et comparent son
estimation à sa mesure : c'est ainsi qu'on choisit entre les méthodes pour un ensemble de points donné. Sur les
moyennes de juillet 2026 des 25 stations situées à moins de 160 km de Montréal, la racine de l'erreur quadratique
moyenne de la validation croisée est de 0,89 °C pour la pondération par l'inverse de la distance et de 0,84 °C pour
le krigeage ([geo_krige](../operators/geo_krige.md#common-uses)).

| Entrée | Genre | À quoi elle répond | R |
|---|---|---|---|
| [geo_idw](../operators/geo_idw.md) | opérateur | une valeur en tout lieu, tirée des points qui l'entourent | `gstat::idw` |
| [geo_variogram, geo_variogram_fit](../operators/geo_variogram.md) | opérateurs | le semi-variogramme et son modèle | `gstat::variogram`, `fit.variogram` |
| [geo_krige_points, geo_krige_cv, geo_idw_cv](../operators/geo_krige.md) | opérateurs | une valeur en tout lieu tirée du variogramme, son degré de certitude, et la méthode qui se trompe le moins | `gstat::krige`, `krige.cv` |
| [geo_tps_points](../operators/geo_tps.md) | opérateur | une surface lisse qui passe par les points, ou près d'eux (spline de plaque mince) | `fields::Tps` |
