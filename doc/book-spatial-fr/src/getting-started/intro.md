# Premiers pas {#getting-started}

Mon extension spatiale pour SuperDB est une bibliothèque de fichiers sources SuperSQL.  Il n'y a
rien à compiler : avec la commande `super` de SuperDB installée, une requête inclut
les fichiers dont elle a besoin avec `-I` et appelle leurs fonctions et leurs opérateurs.

Pressé?  [Parcourez simplement En bref](tldr.md).

Sinon,
* [installez la bibliothèque](install.md), puis
* [trouvez où vous êtes](where-are-you.md), le « Hello World » de la
  géométrie : quelles zones contiennent un point, et à quelle distance sont les autres.

L'extension ne change pas le fonctionnement de `super` : tout ce que dit la
[documentation de SuperDB](https://superdb.org/getting-started/intro.html)
s'applique.  Les fonctions scalaires, et les opérateurs qui traitent une ligne à la fois,
s'exécutent partout, sur des fichiers ou sur l'entrée standard.  Les opérateurs qui mettent deux
couches en relation (quelle région contient chaque point, quels polygones se touchent) lisent des tables
préparées dans une [base de données SuperDB](https://superdb.org/database/intro.html),
créée avec `super db`.
