# Modèles géographiquement pondérés {#geographically-weighted-models}

Des moyennes, des corrélations et des régressions dont les valeurs varient d'un lieu à l'autre.

**Pourquoi la relation peut varier.** Une régression globale donne une seule pente pour tout le territoire : le prix
des maisons augmente de tant par pièce. Or la relation n'est peut-être pas la même partout ; une pièce peut valoir
davantage en ville qu'à la campagne. Un modèle géographiquement pondéré ajuste une régression par lieu, en pondérant
les observations selon leur distance à ce lieu. On obtient ainsi une pente par lieu, qu'on peut cartographier. La
largeur de bande fixe l'étendue du « local ». Une pente locale qui change d'un lieu à l'autre ne prouve pas, à elle
seule, une différence réelle, car des estimations voisines partagent l'essentiel de leurs données ; les pages
donnent les diagnostics nécessaires.

**Préalables.** Connaître la régression linéaire (coefficients, résidus, R²) ; les pages expliquent la pondération
géographique.

| Entrée | Genre | Questions traitées | R |
|---|---|---|---|
| [geo_gwss](../operators/geo_gwss.md) | opérateur | les moyennes, les dispersions et les corrélations locales | `GWmodel::gwss` |
| [geo_gwr, geo_gwr_bw](../operators/geo_gwr.md) | opérateurs | une régression dont les pentes varient dans l'espace, et sa largeur de bande | `GWmodel::gwr.basic`, `bw.gwr` |
