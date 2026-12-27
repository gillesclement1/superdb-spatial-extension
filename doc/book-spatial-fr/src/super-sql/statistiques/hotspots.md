# Points chauds et taux {#hot-spots-and-rates}

Où les valeurs se concentrent, comment cela change dans le temps, et quels taux ne paraissent extrêmes que parce que la population est petite.

**Deux questions différentes.** Un *point chaud* est une zone dont le voisinage, pris dans son ensemble, a des
valeurs élevées : pas une seule valeur élevée, mais une grappe de valeurs élevées (le Gi\* de Getis-Ord, qui lit les
[Pondérations spatiales](weights.md)). Un *taux* (cas pour 1 000 personnes) est instable là où la population est
petite : un village de 200 habitants avec un cas a le taux d'une ville de 200 000 habitants avec 1 000 cas, et les
taux les plus extrêmes d'une carte sont souvent ceux des plus petits lieux. Le lissage bayésien empirique
([geo_eb_rate](../operators/geo_eb_rate.md)) ramène chaque taux vers une moyenne, d'autant plus fortement que sa
population est petite. Ni l'un ni l'autre ne dit pourquoi les valeurs sont élevées.

| Entrée | Genre | À quoi elle répond | R |
|---|---|---|---|
| [geo_gi, geo_gi_star](../operators/geo_gi.md) | opérateurs | points chauds et points froids | `spdep::localG` |
| [geo_emerging_hotspots](../operators/geo_emerging_hotspots.md) | opérateur | points chauds et points froids dans le temps, et leur tendance | `sfdep::emerging_hotspot_analysis` |
| [geo_eb_rate](../operators/geo_eb_rate.md) | opérateur | taux des petites populations, lissés | `spdep::EBest`, `EBlocal` |
