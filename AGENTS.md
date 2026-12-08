# AGENTS.md — SmoreGSA.jl

Operational notes for coding agents: what the package is, the commands that work, what must
not break, and what looks wrong but is deliberate. The workflow rules (design brief, branch
names, when to commit, definition of done, naming conventions) are in [CLAUDE.md](CLAUDE.md)
and are not repeated here. The behavioural specification is [PRD.md](PRD.md).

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
| `src/sensitivity/sampling.jl` | `_buildCMCallable` (the function GlobalSensitivity.jl calls), `_validatePriorVsGrid`, `_defaultOutputFn` |
| `src/sensitivity/methods.jl` | `EFAST` |
| `src/sensitivity/efast.jl`, `src/sensitivity/morris.jl` | `_runSensitivity` for each method |
| `src/sensitivity/results.jl` | `SensitivityResult`, `sensitivity_S1`, `sensitivity_ST`, `_n_outputs` |
| `ext/SmoreGSAPlotsExt.jl` | plot recipe, loaded with RecipesBase.jl |
| `test/runtests.jl` | all tests |
| `docs/` | Documenter site; `docs/src/dev/architecture.md` has the call flow and the invariants in full |

The "Repository Structure" tree in `CLAUDE.md` lists `cm_sample.jl` and `interp.jl`, which
no longer exist (their contents are in SmoreBase.jl), and an `AbstractGSAMethod` type that
does not exist (methods subtype `GlobalSensitivity.GSAMethod`). The table above is current.

## Commands

Run all of them from the repository root.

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
  the grid). Every other combination throws. There is no nearest-neighbour code.
- The CM prior's support must lie inside the grid; `_validatePriorVsGrid` enforces it once,
  before the analysis.
- Only the first condition is evaluated (`conditions[1]`).
- Plots.jl and Makie.jl are not dependencies. RecipesBase.jl is a weak dependency. There is
  no Makie.jl extension, and one is not to be added.
- No model-specific code here; worked examples belong to SmoreExamples.jl.

## Documentation conventions

- Pages under `docs/src/` use tier blocks: `!!! tierbrief`, `!!! tierfull`, then the code,
  then `!!! tierdev`, always in that order within a section. No code block inside a tier
  block. The depth selector offers Code / Brief / Full / Dev.
- Tier blocks describe the package as it is now: no dates, decisions or history.
- `docs/tiercheck.jl`, included by `docs/make.jl`, warns when tier blocks are out of order
  or use an unknown tier name; treat its warnings as errors.
- `docs/src/assets/tiers.css`, `docs/src/assets/tiers.js` and `docs/tiercheck.jl` are shared
  with the sites of the other Smore.jl packages; do not edit them here alone.
- Only `architecture.md` goes under `docs/src/dev/`.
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
- An open CI side falls back to the end of the SM prior range stored in
  `uq.fit_result.prior`, not to the range given to `ProfileLikelihood(bounds = ...)`.
- `Morris` is `GlobalSensitivity.Morris` itself, not a wrapper. `EFAST` is a local type
  because `gsa` needs `samples` as a keyword for eFAST.
- Four SmoreBase.jl functions used here are internal there: `_buildBoundsInterpolant`,
  `_evaluate`, `_times`, `_conditions`.
- The tests build `ProfileLikelihoodResult`, `ProfileCurve` and `SMFitResult` by hand with
  positional constructors; a field change in SmoreBase.jl breaks them.
- The test set named "nearest-neighbor exact match" tests no nearest-neighbour code.
- `PRD.md` still describes a nearest-neighbour algorithm and a signature without
  `interpolator`; the code and the docs site are right.
- In the plot recipe the attribute is `groupby`, not `group`: `group` is reserved by
  Plots.jl and breaks dispatch on `SensitivityResult`.
