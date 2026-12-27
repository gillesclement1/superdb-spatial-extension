# Semis de points {#point-patterns}

Où se trouve un ensemble de points, sa dispersion, où il est dense, et si ses points se regroupent plus que le hasard ne les placerait.

**De la description au test.** Les premiers opérateurs décrivent un ensemble de points : son centre (la moyenne des
positions, et non le centroïde d'une géométrie), la dispersion des points, et les lieux où ils sont denses, sous
forme de surface lisse en points par km² (une densité, et non une probabilité). Les autres comparent un semis au
*hasard spatial complet*, des points jetés de façon indépendante et uniforme sur la zone : sont-ils plus rapprochés
(regroupés) ou plus régulièrement espacés (réguliers) que le hasard ne les placerait? La réponse dépend de la zone
d'étude et, pour la densité et le K de Ripley, de l'échelle : la largeur de bande ou la distance. Calculez à plus
d'une échelle.

| Entrée | Genre | À quoi elle répond | R |
|---|---|---|---|
| [geo_mean_center, geo_std_distance, geo_std_ellipse](../operators/geo_centrography.md) | opérateurs | centre, dispersion et direction des points | `aspace::calc_mnc`, `calc_sdd`, `calc_sde` |
| [geo_kde, geo_kde_sum, geo_kde_bandwidth](../operators/geo_kde.md) | opérateurs | densité des points (noyau quartique) | `spatstat::density.ppp`, `bw.scott`, `bw.nrd0` |
| [geo_clark_evans](../operators/geo_clark_evans.md) | opérateur | points regroupés, aléatoires ou réguliers | `spatstat::clarkevans.test` |
| [geo_kest](../operators/geo_kest.md) | opérateur | la même chose à chaque distance, avec corrections des effets de bord (K et L de Ripley) | `spatstat::Kest`, `Lest` |
| [geo_quadrat_test](../operators/geo_quadrat_test.md) | opérateur | points répartis également, ou non, sur une grille de quadrats | `spatstat::quadrat.test` |
| [geo_relrisk, geo_relrisk_bw](../operators/geo_relrisk.md) | opérateurs | où les cas sont plus fréquents que les témoins, et la largeur de bande | `spatstat::relrisk`, `bw.relrisk` |
