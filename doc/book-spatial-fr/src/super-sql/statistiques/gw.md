# Modèles géographiquement pondérés {#geographically-weighted-models}

Des moyennes, des corrélations et des régressions dont les valeurs varient d'un lieu à l'autre.

**Pourquoi la relation peut varier.** Une régression globale donne une seule pente pour tout le territoire : le prix
des maisons augmente de tant par pièce. La relation n'est peut-être pas la même partout : une pièce peut compter
davantage en ville qu'à la campagne. Un modèle géographiquement pondéré ajuste une régression par lieu, en pondérant
les observations selon leur distance à ce lieu : une pente par lieu, qu'on peut cartographier. La largeur de bande
décide à quel point « local » est local. Une pente locale qui change d'un lieu à l'autre ne prouve pas, à elle seule,
une différence réelle : des estimations voisines partagent la plupart de leurs données, et les pages donnent les
diagnostics.

**Préalables.** La régression linéaire (coefficients, résidus, R²) ; les pages expliquent la pondération
géographique.

| Entrée | Genre | À quoi elle répond | R |
|---|---|---|---|
| [geo_gwss](../operators/geo_gwss.md) | opérateur | moyennes, dispersions et corrélations locales | `GWmodel::gwss` |
| [geo_gwr, geo_gwr_bw](../operators/geo_gwr.md) | opérateurs | une régression dont les pentes varient dans l'espace, et sa largeur de bande | `GWmodel::gwr.basic`, `bw.gwr` |
