# Changelog

All notable changes to atom-tools are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow
[Semantic Versioning](https://semver.org/).

## [1.1.0] - 2026-12-22

### Changed

- **JavaScript routes are read from the usages slice's `code` field.** atom now puts the
  resolved callee name (`express:Router`, `@babel/parser:parse`) in `resolvedMethod` and the
  call's source text in a new `code` field, so the converter matches routes against `code`
  first and falls back to `resolvedMethod` for slices from older atom versions. Text from
  `require(` and `import(` calls is skipped so module specifiers no longer show up as
  endpoints. OpenAPI output is unchanged on juice-shop, nestjs-realworld,
  node-express-boilerplate and node-express-realworld.
- The Docker image installs cdxgen from `@cdxgen/cdxgen` (13.x). The old `@cyclonedx/cdxgen` package stops at 12.9.1.
- The Docker image runs Node.js 24 from AlmaLinux's `nodejs24` packages instead of Node.js 22,
  since cdxgen 13 requires Node.js 24 or newer.
- The Docker image pins atom 4.0.9, atom-parsetools 2.0.7, cdxgen 13.11.0 and
  cdxgen-plugins-bin 4.6.0, whose golem, rusi and kosi mark request values resolved from
  `Forwarded` and `X-Forwarded-*` headers as `proxy-derived` sources. It runs Java 25 instead
  of 21, and ships the Android command line tools 22.0 with platform 37.2 and build-tools
  37.0.0.
- The Docker image no longer installs LLVM 18. The wheels of blint's disassembler carry their
  own LLVM.
- Fuzzy filtering calls rapidfuzz directly and the thefuzz dependency is gone. Matching results
  are unchanged, with rapidfuzz 3.x and 4.x. `uv` installs rapidfuzz 4 on Python 3.11 and newer;
  `pip` stays on 3.x because cleo requires it.
- The `mcp` extra needs version 2 of the MCP SDK (`mcp>=2.0.0,<3`). The tools, their arguments
  and their structured results are the same. The text form of a structured result is now
  compact JSON, and the server reports the atom-tools version.
- The minimum versions are now cleo 2.1.0 (older releases require rapidfuzz 2)
  and, to build the package, setuptools 77.

### Fixed

- A package subpath in a JavaScript or TypeScript import, such as `require("primeng/button")`,
  no longer becomes an OpenAPI path with no operations (#106).
- `explain --mcp` writes its log messages to stderr. The start-up message went to stdout, where
  MCP clients read protocol messages.

## [1.0.5] - 2026-10-07

### Added

- **`convert -t scala` reads scalasem version 2 reports.** Every framework's
  routes come from the report's `endpoints[]`: Play, tapir, http4s, cask,
  zio-http, akka-http, pekko and scalatra. The usages slice is optional, and
  the title comes from the report's project path.
  - Each operation records its declaration in `x-atom-usages`.
  - Anonymous captures and wildcards become named path parameters.
  - A route that serves any method is expanded to every verb and marked
    `x-scalasem-any-method`.
  - One path and method declared twice keeps every handler in
    `x-scalasem-handlers`.
  - A verb an OpenAPI path item cannot carry is listed in
    `x-scalasem-unsupported-methods`.
  - Version 1 semantics slices convert as before.

### Changed

- The Docker image bundles cdxgen-plugins-bin 4.1.1.
  - Its rusi runs its data-flow fixpoints to convergence, so it reports flows
    through deep call chains and loops that 4.0.4 missed.
  - Its golem stamps every data-flow slice with a reachableFromRoots verdict
    computed on the RTA call graph from the resolved entry roots, and records
    how the verdicts were computed in a dataFlow.sliceReachability section that
    also lists the packages reached through non-init code. Library projects
    skip the verdict instead of labelling every exported API unreachable.
  - Its dosai runs on musl hosts; the musl packages previously installed the
    binary under a name cdxgen never resolved.

## [1.0.4] - 2026-09-30

### Fixed

- **Every rusi sink category has a tag.** `filesystem-read`,
  `filesystem-open`, `filesystem-delete` and `filesystem-permission` are
  `file-io`, like `filesystem-write`. `html-response` is `framework-output`,
  like `http-response`, and `network-connect` is `service-egress`. Their sink
  nodes had no tag, so `filter`, `stats` and SARIF rule derivation saw no
  sink on those flows. rusi 4.0.3 reports them on ordinary code: `File::open`,
  `OpenOptions::open`, `remove_dir_all` and `set_permissions`.

### Changed

- The Docker image bundles cdxgen-plugins-bin 4.0.4.
  - Its rusi follows taint through pattern bindings, struct fields, statics
    and lock guards, and it reports path-taking filesystem calls. It fires
    `get` and `send` only on HTTP clients and request builders.
  - Its kosi checks every vararg argument, treats Java NIO and
    `kotlin.io.path` I/O as path-traversal sinks, and follows taint through
    `StringBuilder` scopes and shared static and singleton-bean state. It
    names framework calls from a file's imports when no classpath is given.
  - Its plugins manifest and helper SBOMs cover every bundled helper and
    list only what each binary contains.
  - Neither engine's report schema changed.

## [1.0.3] - 2026-09-25

### Fixed

- **A route kosi could not prove a path for is named, not hidden** (#95). A DSL
  route whose own path is computed at run time (Ktor `get(p) { }` over a
  parameter, a grown list, a computed string) now lands in a new
  `x-kosi-path-unresolved-routes` list with kosi's reason. It is a registration
  kosi saw with an unknown URL, which `x-kosi-unmounted-handlers` (a handler
  kosi never saw registered) misdescribed.
- **attack-surface carries kosi's `pathUnresolved`** as `PathUnresolved` and
  renders `[path unresolved — <reason>]`. Every path-less route in one file
  used to collapse into the first one, because the de-duplication key was
  method, path, kind and file; path-less records are now told apart by
  handler and line.
- **`convert -t kotlin` stays valid on anonymous placeholders.** JAX-RS and
  http4k `/{.*}` name no parameter; it became `/{.{path}}`, which no validator
  accepts. A placeholder that is not a name is now a numbered wildcard, `*` is
  a catch-all only outside braces, and a reported path parameter that is not a
  name (http4k's `{$}` anchor in older kosi reports) is never declared. The
  whole http4k tree (349 paths) converts to a document with 0 validation
  errors.
- **Hyphenated and dotted parameter names stay names.** The placeholder walk
  above read Javalin's `{user-id}` (and `{a.b}`) as a wildcard, renamed it
  `{path}` while the parameter kept its name, and one such route made the
  whole document invalid. Names now follow kosi's grammar; a nested regex
  brace (`{id:\d{3}}`) no longer leaves a stray `}`; and a reported path
  parameter the template does not carry is never declared.
- **A mapping over a constant kosi could not fold is a path-unresolved
  route**, like a DSL route: `@GetMapping(LibPaths.USERS)` names its verb,
  so it is a registration with an unknown URL, not an unmounted handler.

### Changed

- The Docker image bundles cdxgen-plugins-bin 4.0.2. Its kosi publishes one
  route per element for loop-registered paths instead of the loop variable's
  name (`/vroute`). It publishes Spring and JAX-RS mappings that a controller
  inherits from a base class or interface, under the nearest class-level path.
  It folds mapping paths written as constants, templates and concatenations
  the way the compiler scopes them (kuvasz's `"${API_V2_PREFIX}/monitors"`),
  and never guesses a same-named constant. Its native binary no longer exits 3
  on larger repositories.

## [1.0.2] - 2026-09-23

### Fixed

- **`convert -t kotlin` produces a valid OpenAPI document that keeps every kosi
  endpoint** (#92). Duplicate `operationId`s made documents invalid whenever one
  handler backed several operations; they are now unique, with the handler kept in
  `x-kosi-handler`. Routes kosi reports as serving any method (`anyMethod`) expand
  to every verb, marked `x-kosi-any-method`; an unproven base path travels as
  `x-kosi-path-unresolved`; two handlers at one path and method keep both in
  `x-kosi-handlers`. Endpoints `paths` cannot hold are listed, never dropped, in
  `x-kosi-non-http-endpoints`, `x-kosi-unmounted-handlers`,
  `x-kosi-method-unresolved` and `x-kosi-unsupported-methods`. Needs kosi from
  cdxgen-plugins-bin 4.0.1 for the path fixes on the engine side.

### Added

- **The convert command reads kosi (Kotlin) reports** with `-t kotlin` (alias `-t kt`),
  the same direct-report path rusi and golem already had. kosi records the served methods
  as a list on a single endpoint record, so a route serving GET and POST becomes two
  operations; the path/query parameter tables become OpenAPI parameters (names only, so
  the schemas are strings); `consumes`/`produces` shape the request body media types and
  the default 200 response. The honesty rules carry over: an endpoint with no resolved
  HTTP method is skipped rather than asserted under an invented verb, and a
  `substantiated: false` endpoint (declared, handler never read) carries
  `x-kosi-substantiated: false` so its silence reads as unexamined, not clean.
- **kosi's "how much did I actually read" fields are carried, not dropped.**
  Three of them, each the difference between a measurement and a silence:
  - `apiEndpoints[].substantiated` — false when kosi declared a route and
    read none of the code behind it. The entry point stays in the attack
    surface (it is really declared) and is rendered `declared only — handler
    code not read`, with a reach line saying zero flows there mean
    unexamined, not clean. An unexamined route presented as a clean one is
    the worst thing this document can do.
  - `stats.sourceCoverage` — files discovered against files present, with
    test files counted separately because a source root is a MAIN source
    root. A run that read a tenth of the non-test sources and found nothing
    now says so in the diagnostics, and the numbers ride in the provenance.
  - `runtime` — kosi declared this section and its writer silently dropped
    it; kosi now writes it and atom-tools reads it. `native_image` is the
    one that matters: kosi ships a native binary and a fat jar built from
    different metadata, and which artifact answered is a fact about how far
    to trust the report.

- **kosi (Kotlin/JVM) is the fifth engine** atom-tools reads, alongside atom,
  dosai, golem and rusi. kosi emits one camelCase envelope
  (`schemaVersion: "kosi/1"`); its `dataFlow.slices[]` carry the engine's own
  severity (critical/high/medium/low, so `severity_source` is "engine"), its
  `apiEndpoints[]` carry the requirements declared at the sites kosi models
  (`authentication`), the Android/servlet `exported` verdict, and — where
  `--endpoint-sources` seeded the handler parameters — the engine's own
  endpoint→slice links (`sliceIds`), the one direct flow link in the
  ecosystem besides dosai's per-entry-point verdicts. Six of kosi's
  security-pack sink categories map onto the shared tag vocabulary
  (`process-exec`→`shell-exec`, `crypto-asset`→`crypto`,
  `hardcoded-secret`→`sensitive-data`, `js-injection`→`code-execution`,
  `log-injection`→`log`, `prompt-injection`→`ai-prompt`); `xss` joins the
  extended tag set as a genuinely new tag; the propagation-mechanics
  categories and those with no honest target stay deliberately unmapped.
- **attack-surface reads kosi's declared authentication** — the second
  engine after dosai whose endpoints can leave `unknown-auth`. A non-empty
  `authentication` list lifts the endpoint to `authenticated-http` (evidence
  carried as `ExposureEvidence` and printed beside the entry point);
  `security-constraint(denied)` is a **deny rule**, not a login, and maps to
  `internal`; `exported: false` maps to `internal`. An **empty declaration
  is not a denial**: kosi endpoints with no declared requirement stay in
  `unknown-auth`, and no `anonymous` tier is ever derived from kosi data.
  kosi endpoints with an empty `httpMethod` list print the path alone
  rather than asserting "ANY".
- **crypto-reach reads kosi's crypto block** at the grain each record kind
  supports: operations carry an enclosing function and join at function
  grain; materials and findings carry a file position and join at file
  grain; assets, protocols and libraries carry no location at all and are
  rendered as inventory only.
- **graph reads kosi's call graph**, including its per-node
  reachability-from-root-scopes verdicts, which the dead-code metric reports
  as the engine's own liveness verdict.
- kosi fixtures under `test/data/ecosystem/` (whole, untrimmed reports from
  the 0.2.0 darwin-arm64 binary, command lines and caveats in
  `test/data/ecosystem/PROVENANCE.md`) with goldens for ingest, attack
  surface, drift, graph, explain and crypto-reach.

### Changed

- **The Docker image bundles kosi alongside rusi and golem**, from
  cdxgen-plugins-bin v4.0.1 (`CDXGEN_PLUGINS_BIN_VERSION` bumped from 3.1.0), with the
  same per-asset sha256 verification. kosi publishes linux natives only for amd64 and
  arm64 — the two platforms the image CI builds; any other architecture takes the new
  `kosi-portable.jar` release asset instead, installed as a `kosi` wrapper script that
  runs the jar through the image's JDK (the invocation shape cdxgen itself uses).
- **The kosi fixtures were regenerated against a current kosi** (2026-09-21),
  and every count the kosi tests assert moved with them. All in the direction
  of the engine finding more: `dsl-media-auth` 11 endpoints to 17 (2 with a
  declared auth requirement to 9, as `meta-security`, `contract-security` and
  `auth-handler` now fold) and its call graph 64/13 static-only to 83/52 with
  lambda-valued calls resolved; `android-manifest-app` 5 endpoints to 6.
  Manifest endpoints now carry a relative `position.filename` where they
  carried an absolute one. Slices have dropped `reachableFromRoots`/
  `rootWitness` for `pathKind`/`frames`/`framesCutBy`; the adapter reads both
  spellings, so reports from either era still parse.
  `test/data/ecosystem/PROVENANCE.md` records the old and new numbers side by
  side, because a reader comparing against git history needs to know which
  differences are the engine improving.
- The `attack-surface` console header now says "dosai and kosi classify
  authentication" on reports that involve kosi; other reports keep the
  previous wording, so no existing rendering changes.

## [1.0.1] - 2026-09-22

### Fixed

- **The built wheel and sdist now include `atom_tools.lib.adapters`.** The
  explicit `packages` list in `pyproject.toml` omitted the subpackage, so
  setuptools silently dropped it and every non-editable install failed at
  import with `No module named 'atom_tools.lib.adapters'`, breaking
  `convert` for all five backends. Running from a source checkout or with
  `pip install -e .` masked the problem. PyPI cannot replace version 1.0.0,
  so installs from there must upgrade to 1.0.1.
- **`atom-tools --version` now reports the installed version** instead of a
  literal that had drifted to disagree with the package metadata: the 1.0.1
  wheel introduced itself as 1.0.0. `__version__` is read from
  `importlib.metadata`, with the literal kept only as the fallback for a
  source checkout that was never installed.
- **`merge-slices --help` no longer crashes.** The command's help text showed
  a literal `{"reachables": [...]}` example; cleo runs help through
  `str.format`, so the bare braces were read as a replacement field and the
  command errored out with `KeyError: '"reachables"'` before printing the
  options. The braces are now escaped and the example renders as intended.

## [1.0.0] - 2026-09-19

atom-tools now reads the reports of the whole AppThreat analysis ecosystem —
atom slices (Java, JavaScript, Python, Ruby, ...), dosai (.NET), golem (Go) and
rusi (Rust) — not only atom slices. Six new analysis commands work on any of
the four, mixed freely, and the pre-existing commands keep their exact
behaviour on atom slices (pinned by digest, see
`test/data/ecosystem/PROVENANCE.md`).

### Added — new commands

- **ingest** — turn dosai, golem, rusi or atom reports into one unified flow
  document (`-f json`), or back into an atom-compatible reachables document
  with `--emit reachables` so every existing command can consume engine
  reports. Unified documents round-trip: every report-taking command also
  accepts a unified document as input.
- **attack-surface** — entry points grouped by exposure tier, with what each
  one reaches. Only dosai classifies authentication; every other engine is
  rendered as unknown-auth, stated as a gap rather than a verdict. Reach is
  computed by anchoring each endpoint handler in the engine's own call graph;
  "reaches nothing" and "not computed" always render differently.
- **drift** — compare two runs of the same engine (`--old`/`--new`) and report
  what changed: flows added, removed, moved (identity is built from analysis
  facts, so a flow whose location moved is reported as moved, never as added
  plus removed) and witness changes. Coverage gates: a run that analysed
  materially fewer files, or that the engine reported as truncated, trips
  `--fail-on` regardless of the selected keys.
- **graph** — call-graph chokepoints and blast radius: the nodes that sit on
  the most source→sink paths. Metrics: `chokepoints` (default), `dead-code`
  (with a root-set verdict), `centrality` (optionally joined with atom's own
  algorithm output via `--algorithms`), `scc`. Reads golem's own reachability
  depths and roots when present, and fills in only the rest as derived.
- **explain** — deterministic, template-driven narratives for every flow
  (text and markdown; every clause maps to a field, absence is stated, never
  filled with a plausible default), a token-budgeted `-f agent` JSON context
  for consuming agents, `--query` with dosai's compact grammar
  (`flows[sink_category=sql && severity=error]`), and `--mcp`: a read-only,
  file-scoped stdio MCP server exposing `atom.explain_flow`,
  `atom.attack_surface`, `atom.drift`, `atom.graph_hotspots` and `atom.query`.
  The server needs the new optional dependency: `pip install atom-tools[mcp]`.
- **crypto-reach** — join a report's crypto inventory to entry-point
  reachability: is this weak algorithm on a path an entry point reaches?
  The join runs per engine at the granularity the engine's evidence supports
  and every rendering states which one it is using (dosai record-level from
  the engine's own verdicts, rusi function-level, golem package-level at
  best). No cross-engine headline: three granularities do not sum.

### Added — existing commands

- **analyze** — drives the atom CLI for any language (reachables first, then
  usages with `--reuse-atom`), merges chunked output, computes stats and can
  extract OpenAPI endpoints and write SARIF. Long-running subprocesses honour
  `ATOM_TOOLS_SUBPROCESS_TIMEOUT` (default 3600 s) and surface timeouts as
  exit code 124 instead of hanging.
- **merge-slices** — merge atom's chunked reachable output
  (`reachables.json`, `reachables_1.json`, ...) or cross-project slices into
  one de-duplicated document. All reachables commands pick up sibling chunks
  automatically, and bare-array chunks are recognised on load.
- **convert -f sarif** — reachables to SARIF 2.1.0 with codeFlows, tag-driven
  rules and stable fingerprints (code, column and purls included, so GitHub
  does not merge distinct flows), ready for code-scanning upload.
- **stats** — slice analytics for usages, reachables, data-flow and parsedeps
  slices, with `--json` output. Engine reports carry an `analysis` block with
  the engine's own provenance, mode and truncation flag — a truncated run no
  longer reads as a complete one.
- **visualize** — rich console report plus a mermaid.js flowchart (`.mmd`) and
  an HTML page; optional `--mermaid-source` embeds mermaid locally for offline
  rendering; an optional cdxgen CycloneDX SBOM adds licenses and an
  "N of M SBOM components proven reachable" coverage stat.

### Changed

- The one behavioural change to existing commands: `ingest --emit reachables`
  makes `stats`, `visualize`, `convert -f sarif`, `check-reachable` and
  `filter` consume dosai/golem/rusi reports, via the atom-compatible
  reachables document `ingest` emits from them. These commands' own behaviour
  on atom slices is unchanged — verified byte-identical at every step and now
  pinned by digest (`test/test_atom_slice_invariance.py`).
- Engine categories map onto the shared tag taxonomy, so tag-driven consumers
  (stats sources/sinks, filter, SARIF rule derivation) see engine flows
  instead of zero. rusi's positional `param-N` categories stay unmapped on
  purpose: calling them framework-input would assert attacker control the
  engine never claimed.

### Fixed

- **convert** — output is now deterministic across runs: Python's per-process
  hash seed leaked set-iteration order into the document for every origin
  type (two different digests in five runs for `-t rb`); pinned by tests that
  convert under several `PYTHONHASHSEED` values in subprocesses. Ruby also no
  longer emits empty `{}` usage placeholders.
- **query-endpoints** — printed an empty listing for Go, Rust and Ruby slices
  (the usages annotation is attached at the operation level there, not the
  path item), and now accepts every origin type the converter supports.
- **check-reachable** — answered a confident False for every package in a
  golem report because versionless Go purls were dropped from the
  enumeration; purls are kept verbatim. A missing package option now says so
  instead of surfacing as a TypeError.
- **explain** — the agent document's token budget now counts itself and is
  asserted against the real serialization; `ingest --emit reachables` from a
  unified document no longer drops the endpoint table.
- **drift** — a dependency-cache path that matched no root is no longer
  rendered as relative (leading-`./`-only strip); repeated identical flows
  collapse to one line with a count in console/markdown (json keeps every
  record). Root alignment reads the separators the *engine* reported rather
  than the host's `os.sep`, so a report of POSIX paths diffed on Windows
  keeps its checkout root instead of rendering every file at full length.
- **graph** — golem diagnostics render the engine's messages instead of
  Python dict reprs, and the derived-depth count no longer includes external
  nodes the rows it describes exclude.
- **crypto-reach** — renders the fields dosai actually publishes (`use
  DES/RC2/RC4`, not `operation cop1`) and locates items by their recorded
  path, not the basename.
- **visualize** — labels carry full paths, package names and purls (they were
  truncated at 44 characters, cutting exactly the sink expression and the
  package coordinates), soft-wrapped across lines without splitting version
  segments; the help text no longer claims a self-contained HTML page.
- **all report-loading commands** — malformed JSON now reports the file and
  its role (`could not read the report x.json: Expecting value: line 5
  column 1 (char 41)`) instead of a bare character offset into a file that is
  never named; exit codes stay non-zero.
- **merge-slices** — stopped printing the merged result twice.
