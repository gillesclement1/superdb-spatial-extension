# Getting Started

The spatial extension is a library of SuperSQL source files.  There is
nothing to build: with SuperDB's `super` command installed, a query includes
the files it needs with `-I` and calls their functions and operators.

Short on time?  Just [browse the TL;DR](tldr.md).

Otherwise,
* [install the library](install.md), and
* [find out where you are](where-are-you.md), the "Hello World" of
  geometry: which areas hold a point, and how far the others are.

The extension does not change how `super` works: everything in the
[SuperDB documentation](https://superdb.org/getting-started/intro.html)
applies.  Scalar functions run anywhere, on files or standard input.
Operators that work across whole layers read tables prepared in a
[SuperDB database](https://superdb.org/database/intro.html), created with
`super db`.

>[!NOTE]
> A playground that runs the examples in the browser, like SuperDB's, will
> come with a WebAssembly build that includes the library.
