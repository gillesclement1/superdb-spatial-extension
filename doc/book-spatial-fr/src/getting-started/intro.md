# Premiers pas {#getting-started}

L'extension spatiale pour SuperDB est une bibliothèque de fichiers sources SuperSQL, livrée en package : `spatial`
(et `postgis`, pour les noms PostGIS). Elle ne requiert aucune compilation : avec une commande `super` de SuperDB qui
connaît les packages, `super get` les installe, puis chaque requête importe `spatial` et appelle ses fonctions et ses
opérateurs.

Pour un aperçu rapide, consultez la page [En bref](tldr.md).

Pour une présentation progressive :
* [installez la bibliothèque](install.md) ;
* puis [situez un point](where-are-you.md), l'équivalent géométrique du programme « Hello World » : quelles zones
  contiennent un point, et à quelle distance se trouvent les autres ?

L'extension ne modifie en rien le fonctionnement de `super` : toute la
[documentation de SuperDB](https://superdb.org/getting-started/intro.html) reste valable. Les fonctions scalaires et les
opérateurs qui traitent une ligne à la fois s'exécutent dans tous les contextes, sur des fichiers comme sur l'entrée
standard. Les opérateurs qui mettent deux couches en relation (la région qui contient chaque point, les polygones qui se
touchent) lisent quant à eux des tables préparées dans une
[base de données SuperDB](https://superdb.org/database/intro.html), créée avec `super db`.
