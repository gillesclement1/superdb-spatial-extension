# Autocorrélation spatiale {#spatial-autocorrelation}

Les valeurs semblables sont-elles voisines, sur toute la carte et autour de chaque unité ?

**Pourquoi c'est important.** La plupart des statistiques supposent des observations indépendantes. Or les lieux ne le
sont pas : des zones voisines partagent leurs routes, leur économie et leur climat, si bien que leurs valeurs tendent à
se ressembler. L'autocorrélation mesure l'ampleur de cette ressemblance. Une statistique *globale* donne un seul nombre
pour toute la carte (les valeurs semblables sont-elles regroupées, en général ?) ; une statistique *locale* donne un
nombre par zone (cette zone ressemble-t-elle à ses voisines ?). Un résultat local décrit une zone et son voisinage, sans
se généraliser à l'ensemble du territoire. Lisez d'abord la page [Pondérations spatiales](weights.md), qui définit la
notion de voisinage.

| Entrée | Genre | Questions traitées | R |
|---|---|---|---|
| [spatial.moran, spatial.lisa](../operators/geo_moran.md) | opérateurs | l'autocorrélation spatiale globale et locale | `spdep::moran.test`, `localmoran` |
| [spatial.moran_mc, spatial.lisa_perm](../operators/geo_moran_mc.md) | opérateurs | la même autocorrélation, avec des valeurs p obtenues par permutation (reproductibles à partir d'une graine) | `spdep::moran.mc`, `localmoran_perm` |
| [spatial.geary](../operators/geo_geary.md) | opérateur | l'autocorrélation mesurée par les différences entre voisins | `spdep::geary.test` |
| [spatial.joincount](../operators/geo_joincount.md) | opérateur | la contiguïté d'unités de même catégorie | `spdep::joincount.test` |
| [spatial.lee](../operators/geo_lee.md) | opérateur | la covariation de deux valeurs d'un voisinage à l'autre | `spdep::lee.test` |
