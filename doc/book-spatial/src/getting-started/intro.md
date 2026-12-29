# Getting Started

The spatial extension is a library of SuperSQL source files, packaged as
`spatial` (and `postgis`, for the PostGIS names).  There is nothing to build:
with a SuperDB `super` command that knows packages, `super get` installs
them, and a query imports `spatial` and calls its functions and operators.

Short on time?  Just [browse the TL;DR](tldr.md).

Otherwise,
* [install the library](install.md), and
* [find out where you are](where-are-you.md), the "Hello World" of
  geometry: which areas hold a point, and how far the others are.

The extension does not change how `super` works: everything in the
[SuperDB documentation](https://superdb.org/getting-started/intro.html)
applies.  Scalar functions, and operators that handle one row at a time,
run anywhere, on files or standard input.  Operators that relate two
layers (which region holds each point, which polygons touch) read tables
prepared in a [SuperDB database](https://superdb.org/database/intro.html),
created with `super db`.
