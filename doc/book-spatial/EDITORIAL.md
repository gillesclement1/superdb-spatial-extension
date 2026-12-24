# Editorial Guidelines — SuperDB Spatial Extension Book

These guidelines apply to every page of the book (`doc/book-spatial/src`). They come from an editorial audit of the
book (December 2026) and are adapted to how this book is built and checked.

## 0. How this book is built (read first)

- The book's examples are executed: `validation/run-all.sh` ("examples of the book") runs every example and compares
  its output. A page change that touches an example, its input or its expected output must leave `run-all.sh` green.
  Run it with the SuperDB build the repository expects, e.g.
  `PATH=$HOME/atlas-quebec/bin:$PATH LC_ALL=C sh validation/run-all.sh`.
- `doc/book-spatial/src/lib` and `src/scripts` are copies of `lib/` and `scripts/`, checked by `run-all.sh`: never edit
  them in the book; the library is the source of truth.
- The book is written in English. Function and operator names, signatures and outputs are those of `lib/*.spq`.

## 1. Mission

Produce technically accurate documentation that maximizes reader comprehension while preserving technical depth.
Optimize for understanding, not merely brevity. The documentation must help readers build a coherent mental model of
the spatial extension.

## 2. Target Audience

- SuperDB developers unfamiliar with spatial concepts.
- Spatial database practitioners unfamiliar with SuperDB.
- Data architects evaluating the architecture.

Do not assume that readers understand both domains.

## 3. Core Architectural Principles

The book's intellectual thread, to make explicit (introduction, ADM chapter) and to reinforce where relevant:

- **Geometry as data**: a geometry is a value of the Algebraic Data Model (records, arrays, unions, named types), not
  an opaque type.
- **Spatial processing as queries**: preparing, joining and building are SuperSQL pipelines.
- **Spatial indexes as tables**: prepared layers are ordinary tables joined by equality.
- Layer processing through composable operators.
- Explicit transformations and execution semantics.

Explain these principles through concrete examples.

## 4. Information Order

1. What problem does this solve?
2. What does the feature do?
3. Why does it work this way?
4. How does the reader use it?
5. What are its limitations?
6. How is it implemented?

Do not introduce implementation details before explaining their purpose.

## 5. Progressive Disclosure

Level 1: practical understanding. Level 2: technical understanding. Level 3: implementation details. A reader must
understand Level 1 without Levels 2 and 3. Move advanced mathematical and algorithmic details into dedicated
subsections.

## 6. Writing Style

Clear, direct, professional technical English. Prefer active voice, concrete verbs, explicit subjects, descriptive
headings, short focused paragraphs, literal and precise terminology. Avoid unnecessary abstractions, unexplained
acronyms, ambiguous pronouns, excessive parentheticals, promotional language, unsupported generalizations and
artificially complex vocabulary. Do not sacrifice precision to achieve shorter sentences. Keep the book's concision:
an improvement adds understanding, not length.

## 7. Cognitive Load

One major concept at a time. Define unfamiliar terminology before relying on it. Do not introduce several independent
technical concepts in one sentence. When a concept is abstract, give a concrete example first.

## 8. Terminology

Keep a controlled vocabulary, consistent across chapters, aligned with ISO/TC 211 (ISO 19107 spatial schema, ISO 19109
rules for application schema, ISO 19111 referencing by coordinates) and OGC Simple Features where a standard term
exists. The vocabulary lives in a glossary page of the book; a term used in a page is the glossary's term.

Change an existing term only when it is strictly required (a term that is wrong, ambiguous or contradicts another
chapter). PostGIS serves as a de facto industry standard: where the book already uses PostGIS's term (function names,
geometry types, "SRID", "geography", "envelope", "buffer"...), keep it, even if ISO/TC 211 words it differently; at
most add the ISO term once in the glossary as a synonym. A renaming is a P0 item: proposed with its reason, never
applied without validation.

Explicitly distinguish: geometry and feature; geometry and spatial layer; record and named type; scalar function and
operator; operator and multi-step operation (a script); candidate filtering and exact geometric testing; planar
predicates and geodesic measurements; precision, accuracy and resolution; missing values, null values and error values.
Do not introduce alternative terms for stylistic variety.

## 9. Page Opening

Every page immediately establishes its purpose, the problem it addresses, what the reader will learn or accomplish,
and essential prerequisites. Do not open with internal architecture unless architecture is the subject.

## 10. Examples

A substantial example (one that teaches a task, not a one-line illustration in a reference table) states:
1. its objective; 2. its input data; 3. the library files it needs; 4. executable code; 5. expected output;
6. an interpretation of the output (why it is right); 7. limitations or boundary conditions.

Minimal examples before complex ones. Reuse consistent datasets. Every example with an output is executed by
`run-all.sh`; an example that is not executed is marked as illustrative. Never invent execution results: an output
comes from running the example.

## 11. PostGIS Comparisons

PostGIS is a reference, not a prerequisite. Explain the SuperDB feature on its own terms first, then the PostGIS
equivalent. Distinguish equivalent functionality, similar functionality with different semantics, alternative
execution strategies, and unsupported functionality. Similar names do not imply compatibility. No exaggerated claims
about other technologies.

## 12. Geometry and Coordinates

Whenever relevant, state: coordinate reference system (WGS 84 longitude/latitude unless said otherwise), coordinate
order, units (metres, square metres, degrees — linear vs surface units), supported geometry types (say explicitly
whether GeometryCollection is accepted), coordinate quantization (the 1e-7 degree grid), boundary semantics, and the
behavior on empty and invalid geometries. Never present exact predicates on quantized coordinates as unlimited
geographic accuracy.

## 13. Reference Pages

Two forms:

- **Main operators** (e.g. geo_prepare, geo_locate, geo_knn, overlay operators): name; short description; when to use
  it; synopsis; required library files; parameters; input and output types; behavior; examples; limitations; PostGIS
  equivalent; related functions and operators.
- **Function families** (pages grouping several functions): for each function, role, when to use it, types,
  limitations and PostGIS equivalent, in a table or a short entry.

Include only applicable sections.

## 14. Algorithm Explanations

Describe the problem, the conceptual approach, the stages and the reason for each, the expected result and the
limitations. Use diagrams when text alone is hard to follow. Do not substitute mathematical terminology for an
intuitive explanation.

## 15. Performance Claims

Distinguish observed from theoretical performance. Give the benchmark context (dataset size, features and
coordinates, software versions, hardware, memory, time, method). Do not generalize beyond those conditions. Benchmarks
go to a dedicated benchmarks page, linked from the functional pages.

## 16. Feature Status

Distinguish implemented, experimental, known limitations, proposed, and future directions. Do not describe planned
features as available. Do not promise future functionality.

## 17. Visual Communication

Recommend diagrams that materially improve comprehension: geometry structures, coordinate array nesting, spatial
indexes and grid keys, spatial joins, polygon boundaries, DE-9IM relationships, coordinate transformations, geometry
construction, layer preparation, multi-step processing. Each diagram has a clear teaching purpose.

## 18. Technical Integrity

Preserve all verified technical facts. Never invent or silently modify function signatures, operator names,
parameters, dependencies, supported types, coordinate systems, error behavior, benchmark results or compatibility
requirements. Check a claim against `lib/` and the validation before writing it. Flag contradictions for technical
review (P0) instead of resolving them by guess. Editorial improvements must not change technical semantics.

## 19. Cross-Chapter Consistency

Concepts introduced before they are needed; consistent terminology; function names that match their reference
entries; limitations that do not contradict other chapters; consistent example conventions; meaningful
cross-references. Each reference page stays understandable on its own.

## 20. Priorities

| Priority | Nature | Action |
|---|---|---|
| P0 | Technical contradiction or major ambiguity | Human validation before any change |
| P1 | Major obstacle to comprehension | Rewrite first |
| P2 | Pedagogical or structural improvement | Recommended revision |
| P3 | Style, flow, uniformity | Editorial revision |

Keep what works; do not rewrite pages wholesale.

## 21. Final Quality Gate

Before approving a page: Can the reader identify its purpose immediately? Is the problem explained before the
solution? Are prerequisites and terminology clear? Is the information logically ordered? Are examples understandable
and reproducible (`run-all.sh` green)? Are claims qualified? Are limitations visible? Is the page consistent with the
rest of the book?

If a technically knowledgeable reader must guess what a sentence means, revise it. If a technical fact cannot be
verified, flag it instead of inventing it.
