# Semis de points {#point-patterns}

Où se trouve un ensemble de points, quelle est sa dispersion, où il est dense, et si ses points sont plus regroupés que
ne l'expliquerait le seul hasard.

**De la description au test.** Les premiers opérateurs décrivent un ensemble de points : son centre (la moyenne des
positions, et non le centroïde d'une géométrie), leur dispersion, et les lieux où ils sont denses, sous forme d'une
surface lisse exprimée en points par km² (une densité, et non une probabilité). Les autres opérateurs comparent un semis
au *hasard spatial complet*, c'est-à-dire à des points répartis de façon indépendante et uniforme sur la zone : les
points sont-ils plus rapprochés (regroupés) ou plus régulièrement espacés (réguliers) que ne l'expliquerait le seul
hasard ? La réponse dépend de la zone d'étude et, pour la densité et le K de Ripley, de l'échelle : la largeur de bande
ou la distance. Il convient donc de répéter le calcul à plusieurs échelles.

| Entrée | Genre | Questions traitées | R |
|---|---|---|---|
| [spatial.mean_center, spatial.std_distance, spatial.std_ellipse](../operators/geo_centrography.md) | opérateurs | le centre, la dispersion et la direction des points | `aspace::calc_mnc`, `calc_sdd`, `calc_sde` |
| [spatial.kde, spatial.kde_sum, spatial.kde_bandwidth](../operators/geo_kde.md) | opérateurs | la densité des points (noyau quartique) | `spatstat::density.ppp`, `bw.scott`, `bw.nrd0` |
| [spatial.clark_evans](../operators/geo_clark_evans.md) | opérateur | la répartition des points : regroupée, aléatoire ou régulière | `spatstat::clarkevans.test` |
| [spatial.kest](../operators/geo_kest.md) | opérateur | la même question à chaque distance, avec correction des effets de bord (K et L de Ripley) | `spatstat::Kest`, `Lest` |
| [spatial.quadrat_test](../operators/geo_quadrat_test.md) | opérateur | la répartition égale, ou non, des points sur une grille de quadrats | `spatstat::quadrat.test` |
| [spatial.relrisk, spatial.relrisk_bw](../operators/geo_relrisk.md) | opérateurs | les lieux où les cas sont plus fréquents que les témoins, et la largeur de bande | `spatstat::relrisk`, `bw.relrisk` |
