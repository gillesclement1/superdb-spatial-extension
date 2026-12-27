# Autocorrélation spatiale {#spatial-autocorrelation}

Les valeurs semblables sont-elles voisines, sur toute la carte et autour de chaque unité?

**Pourquoi c'est important.** La plupart des statistiques supposent que les observations sont indépendantes. Les
lieux ne le sont pas : les zones voisines partagent leurs routes, leur économie et leur climat, et leurs valeurs ont
tendance à se ressembler. L'autocorrélation mesure à quel point. Une statistique *globale* donne un seul nombre pour
toute la carte (les valeurs semblables sont-elles regroupées, en général?) ; une statistique *locale* donne un nombre
par zone (cette zone ressemble-t-elle à ses voisines?). Un résultat local décrit une zone et son voisinage ; il ne se
généralise pas au territoire. Lisez d'abord [Pondérations spatiales](weights.md) : c'est là que « voisin » est défini.

| Entrée | Genre | À quoi elle répond | R |
|---|---|---|---|
| [geo_moran, geo_lisa](../operators/geo_moran.md) | opérateurs | l'autocorrélation spatiale globale et locale | `spdep::moran.test`, `localmoran` |
| [geo_moran_mc, geo_lisa_perm](../operators/geo_moran_mc.md) | opérateurs | la même, avec des valeurs p par permutation (reproductibles à partir d'une graine) | `spdep::moran.mc`, `localmoran_perm` |
| [geo_geary](../operators/geo_geary.md) | opérateur | l'autocorrélation tirée des différences entre voisins | `spdep::geary.test` |
| [geo_joincount](../operators/geo_joincount.md) | opérateur | des unités de la même catégorie côte à côte | `spdep::joincount.test` |
| [geo_lee](../operators/geo_lee.md) | opérateur | deux valeurs qui varient ensemble d'un voisinage à l'autre | `spdep::lee.test` |
