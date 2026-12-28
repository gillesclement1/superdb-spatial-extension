# Premiers pas {#getting-started}

Mon extension spatiale pour SuperDB est une bibliothèque de fichiers sources SuperSQL. Rien à compiler : une
fois la commande `super` de SuperDB installée, chaque requête inclut avec `-I` les fichiers dont elle a besoin,
puis appelle leurs fonctions et leurs opérateurs.

Vous êtes pressé ? [Parcourez la page En bref](tldr.md).

Sinon,
* [installez la bibliothèque](install.md), puis
* [trouvez où vous êtes](where-are-you.md) : c'est le « Hello World » de la géométrie. Quelles zones
  contiennent un point, et à quelle distance se trouvent les autres ?

L'extension ne modifie en rien le fonctionnement de `super` : toute la
[documentation de SuperDB](https://superdb.org/getting-started/intro.html) reste valable. Les fonctions
scalaires et les opérateurs qui traitent une ligne à la fois s'exécutent partout, sur des fichiers comme sur
l'entrée standard. Les opérateurs qui mettent deux couches en relation (la région qui contient chaque point, les
polygones qui se touchent) lisent quant à eux des tables préparées dans une
[base de données SuperDB](https://superdb.org/database/intro.html), créée avec `super db`.
