# AGENTS.md — SmoreGSA.jl

Notes for coding agents: the working rules, what the package is, the commands that work, what
must not break, and what looks wrong but is deliberate.

## Read first

- [README.md](README.md) — project overview and **Roadmap** (what remains).
- [PRD.md](PRD.md) — behavioral specification for every feature: acceptance criteria and
  edge cases.

Start any feature session by reading the relevant PRD entry and the Roadmap section of
`README.md`.

## Working rules

### Scope

All SmoreGSA feature work belongs here. For work on:
- Core types, SM fitting, UQ → `SmoreBase.jl`
- CM posterior inference → `SmoreFit.jl`
- Worked examples → `SmoreExamples.jl`

### Worktree sessions

When the agent's session runs inside a git worktree (primary working directory ends with
`.claude/worktrees/<name>`), **all file reads and writes must use paths rooted at the
worktree, not the main repo root.** The main repo may appear as an "Additional working
directory" in the environment block — ignore it for file edits.

### Git

Branching rules:
- Never modify `main` directly.
- Default base branch is `main` unless specified otherwise.
- Branch names: `feature/<short-desc>`.
- After merging, delete the feature branch.

**Never stage or commit without explicit instruction.**
The human reviews diffs and stages files themselves. Do not run `git add`, `git stage`, or
`git commit` unless the human explicitly asks you to. You may run read-only git commands
(`git status`, `git diff`, `git log`, `git branch`) freely.

### Required workflow for any change

1. Generate a **design brief** in the assistant response **before any code changes**.
2. Wait for human approval.
   1. Update PRD.md to include new feature or changes.
3. Create the feature branch: `git checkout -b feature/<desc>`.
4. Implement in the feature branch only.
5. Remove the feature from the [README.md](README.md) Roadmap when it is complete.
6. Trim PRD.md to reflect final implementation before merging.
7. Tell the human the branch is ready; they will review, stage, and commit.

**Design brief template:**
```
# Design Brief: [Feature/Refactor Name]

## Motivation
[1-2 sentences: why is this change needed?]

## Scope
- **Files affected:** `src/...`
- **New files:** (if applicable)
- **Breaking changes:** Yes/No

## Proposed Architecture
[2-3 paragraphs or diagram]

## Testing Strategy
- Unit tests for: [list]
- Integration tests: [if applicable]

## Estimated Effort
- Lines of code: ~[estimate]
- Risk level: Low / Medium / High
```

### Definition of done

A feature is complete when **all** of the following are true:

1. **Tests pass:** `julia --project=. -e 'using Pkg; Pkg.test()'` runs green.
2. **Docstrings written:** Every exported function has a docstring with description,
   arguments, return value, and at least one example.
3. **README updated:** the Roadmap no longer lists the feature.
4. **PRD reflects reality:** If implementation deviated, update the PRD entry.
5. **No regressions:** Full test suite has no new failures.

### Naming conventions

- **Functions:** `camelCase` (e.g., `runSensitivity`)
  - `camelCase` distinguishes function calls from variable/field names, consistent with
    ModelManager.jl
- **Internal helpers:** `_camelCase` prefix (e.g., `_runSensitivity`, `_buildCMCallable`)
- **Types / Structs:** `PascalCase` (e.g., `SensitivityResult`, `EFAST`, `Morris`)
- **Constants / module-level refs:** `snake_case` for internal refs; `SCREAMING_SNAKE_CASE`
  for env vars
- **Files:** `snake_case.jl` (e.g., `sensitivity.jl`, `sampling.jl`)
- **Exported vs internal:** public API exported from `src/SmoreGSA.jl`; internal helpers
  prefixed `_`

### Julia environment

- Do not edit `Manifest.toml` or add/bump dependencies without explicit approval.

## What the package does

SmoreGSA.jl runs a global sensitivity analysis of complex model (CM) output with respect to
CM parameters, using a surrogate model (SM) that SmoreBase.jl has fitted and profiled at a
grid of CM parameter sets. The single entry point is `runSensitivity` in
`src/sensitivity/sensitivity.jl`. The sensitivity methods come from GlobalSensitivity.jl;
the types for SMs, priors, CM parameter sets and profiles come from SmoreBase.jl.

Exports (`src/SmoreGSA.jl`): `runSensitivity`, `EFAST`, `SensitivityResult`,
`sensitivity_S1`, `sensitivity_ST`; re-exported `GridCMSample`, `ScatteredCMSample`
(SmoreBase.jl) and `Morris` (GlobalSensitivity.jl).

## Files

| Path | Contents |
|---|---|
| `src/SmoreGSA.jl` | module, includes, exports |
| `src/sensitivity/sensitivity.jl` | `runSensitivity` (four methods; the SM + `AbstractCMSample` one does the work) |
| `src/sensitivity/sampling.jl` | `_buildCMCallable` (the function GlobalSensitivity.jl calls), `_ciBoundTables`, `_defaultOutputFn` |
| `src/sensitivity/methods.jl` | `EFAST` |
| `src/sensitivity/efast.jl`, `src/sensitivity/morris.jl` | `_runSensitivity` for each method |
| `src/sensitivity/results.jl` | `SensitivityResult`, `sensitivity_S1`, `sensitivity_ST`, `_n_outputs` |
| `ext/SmoreGSAPlotsExt.jl` | plot recipe; activated by loading RecipesBase.jl (or any Plots.jl backend) |
| `test/runtests.jl` | all tests |
| `docs/` | Documenter site; `docs/src/dev/architecture.md` has the call flow and the invariants in full |
| `Project.toml` | dependencies, the RecipesBase.jl weak dependency and extension, compat bounds |

When adding a new source file, add its `include(...)` and update `export` in
`src/SmoreGSA.jl`.

## Commands

Run all of them from the repository root. The shell may set `JULIA_PROJECT`; always pass `--project` explicitly.

```
# tests (single file; there is no way to select one test set)
julia --project=. -e 'using Pkg; Pkg.test()'

# docs: set up once, then build (runs the doctests and every @example block)
julia --project=docs -e 'using Pkg; Pkg.develop(PackageSpec(path=pwd())); Pkg.instantiate()'
julia --project=docs docs/make.jl

# doctests only
julia --project=docs -e 'using Documenter, SmoreGSA; DocMeta.setdocmeta!(SmoreGSA, :DocTestSetup, :(using SmoreGSA); recursive=true); doctest(SmoreGSA)'
```

On recent Julia versions (seen with 1.13), `Pkg.develop` writes a `[sources]` table with an
absolute path into `docs/Project.toml`. Do not commit it. `docs/Manifest.toml` and `docs/build/` are ignored
by git.

Both registries must be installed for any of this to resolve: General and
`https://github.com/drbergman-lab/BergmanLabRegistry`.

## Invariants

- The function handed to `GlobalSensitivity.gsa` takes a point of the unit cube. The CM prior
  is applied inside it with `quantile`. Every `_runSensitivity` method passes the bounds
  `[0.0, 1.0]` per CM parameter, never the prior's bounds.
- `uqResults[k]` belongs to row `k` of `cm_sample.params`. Nothing checks this.
- `sensitivity_S1` and `sensitivity_ST` return `[n_outputs × n_cm_params]` for every method;
  `sensitivity_ST` returns `nothing` when the method has no total-order index. The plot
  recipe depends on both.
- CI bounds are interpolated only for `GridCMSample` with `LinearCIInterp` (multilinear on
  the grid). Every other combination throws. There is no nearest-neighbor code.
- The CM prior's support must lie inside the grid; `SmoreBase.validateCMPrior` enforces it once,
  before the analysis, together with one distribution per CM parameter.
- Only the first condition is evaluated (`conditions[1]`).
- Plots.jl and Makie.jl are not dependencies. RecipesBase.jl is a weak dependency. There is
  no Makie.jl extension, and one is not to be added: Makie.jl users build the bar chart
  directly from `SensitivityResult` (see `docs/src/ext/plotting.md`). See `PRD.md` and
  SmoreBase.jl's matching decision.
- No model-specific code here; worked examples belong to SmoreExamples.jl.

## Documentation conventions

- Pages under `docs/src/` use tier blocks: `!!! tierbrief`, `!!! tierfull`, then the code,
  then `!!! tierdev`, always in that order within a section. No code block inside a tier
  block. The depth selector offers Code / Brief / Full / Dev.
- Docstrings (`src/`, `ext/`) have no tier blocks: the REPL would print them literally. A
  docstring runs signature, summary, arguments, returns, `# Examples`, then
  `# Extended help` for longer explanations, with `## Developer notes` inside it for notes
  addressed to people changing or extending the package.
- Tier blocks describe the package as it is now: no dates, decisions or history.
- The depth selector comes from DocumenterTiers.jl
  (`https://github.com/drbergman-lab/DocumenterTiers.jl`), a dependency of the docs
  environment (`docs/Project.toml`). `docs/make.jl` passes `tierAssets(@__DIR__)` as the
  site's assets: when the docs are built it writes `docs/src/assets/tiers.css` and
  `docs/src/assets/tiers.js` (both git-ignored), returns them as the assets, and checks the
  tier blocks of every page, warning when blocks are out of order (brief, full, dev) or use
  an unknown tier name. Treat its warnings as errors.
- Do not add copies of the selector's files to this repository; a change to the selector is
  made in DocumenterTiers.jl.
- The architecture page is hidden from the sidebar below Dev depth by the default `gates`
  keyword of `tierAssets` (`"dev/architecture" => :dev`), which hides every sidebar link whose
  URL path contains `/dev/architecture`, except the link to the page being read. A further
  Dev-only page needs its own `page => :dev` entry in `gates`; without one it shows at every
  depth. Passing `gates` replaces the default, so the list keeps
  `"dev/architecture" => :dev` next to the new entry. Gate pages, not the `dev`
  directory: the development version of the site is deployed under `<root>/dev/`, so a gate
  `"dev" => :dev` would match every link of that version.
- Every code example runs: `jldoctest` in docstrings, `@example` on pages. The docs
  environment therefore needs SmoreBase, Distributions, Plots and Random. Two fenced
  `julia` blocks are the exception and are not run by the build or the doctests: the Sobol
  sketch in `docs/src/dev/architecture.md` and the example in the recipe docstring of
  `ext/SmoreGSAPlotsExt.jl` (the extension module is not in `makedocs`' `modules`). Run
  them by hand after changing them.
- A name that is exported but defined in another package needs a row in the
  "Re-exported names" table of `docs/src/api.md`; `checkdocs = :exports` does not see it.
- Terms: "complex model (CM)", "surrogate model (SM)", "CM parameter set", "prior range",
  "confidence interval (CI)", CI sides are "open" or "bounded". Package names carry ".jl"
  in prose.

## Sharp edges

- `runSensitivity`'s `rng` keyword seeds only the SM parameter draws. GlobalSensitivity.jl
  draws its own design from Julia's default generator. Use `Random.seed!` for a repeatable
  run, in tests and in examples.
- The SM parameter draws are Sobol points with a random shift
  (`SmoreBase.sampleSMParametersInBounds`), not a Latin hypercube, whatever older notes say.
- `SensitivityResult.cm_parameter_names` come from `cm_prior.names`. `cm_sample.names` are
  never read.
- The number of CM parameters is `length(cm_prior.distributions)`; it is not checked against
  the columns of `cm_sample.params`. A mismatch fails further in, with an error that does
  not name the cause (a `BoundsError` when the prior is the shorter one).
- An open CI side falls back to the end of the profiled range (`SmoreBase.ciBox`), which is
  the range given to `ProfileLikelihood(bounds = ...)`, or the SM prior range when that is unset.
- `Morris` is `GlobalSensitivity.Morris` itself, not a wrapper. `EFAST` is a local type
  because `gsa` needs `samples` as a keyword for eFAST.
- Four SmoreBase.jl functions used here are internal there: `_buildBoundsInterpolant`,
  `_evaluate`, `_times`, `_conditions`.
- The tests build `ProfileLikelihoodResult`, `ProfileCurve` and `SMFitResult` by hand with
  positional constructors; a field change in SmoreBase.jl breaks them.
- The test set named "nearest-neighbor exact match" tests no nearest-neighbor code.
- In the plot recipe the attribute is `groupby`, not `group`: `group` is reserved by
  Plots.jl and breaks dispatch on `SensitivityResult`.
- The plot recipe sets every attribute with `-->` except `seriestype` and the `fillrange` of
  the ST segments, plus `label = ""` on the ST segments unless the caller's `label` is a
  matrix with at least `2n` columns. It emits all S1 bars before any ST segment. Plots.jl
  slices a row-matrix attribute such as `color = [:red :blue]` by the position of the
  series, so that order is what gives a bar and its ST segment the same entry, and what
  makes the documented `fillalpha` rule work: a row matrix with `2n` entries gives the bars
  the first `n` and the ST segments the last `n`. The ST segments' `fillalpha` of `0.45` is
  a `-->` default. The ST segments are kept out of the
  legend by setting their `label` to `""`; `primary = false` would not work, because
  Plots.jl's `:bar` series recipe sets `primary := true`.
