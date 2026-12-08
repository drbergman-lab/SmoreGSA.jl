```@meta
CurrentModule = SmoreGSA
```

# Architecture

Where each piece of SmoreGSA.jl lives, how one call flows from a surrogate model (SM) and its profiles to the sensitivity of complex model (CM) output, and what must not break.

## Module map

Seven source files, one extension, one test file.

| Path | What lives there |
|---|---|
| `src/SmoreGSA.jl` | The module: `include`s, the `export` lines, and the re-export of `GlobalSensitivity.Morris` |
| `src/sensitivity/sensitivity.jl` | `runSensitivity`, four methods; the one that takes an SM and an `AbstractCMSample` does the work |
| `src/sensitivity/sampling.jl` | `_buildCMCallable`, which builds the function of the CM parameters that GlobalSensitivity.jl calls; `_validatePriorVsGrid`; `_defaultOutputFn` |
| `src/sensitivity/methods.jl` | The `EFAST` type |
| `src/sensitivity/efast.jl` | `_runSensitivity(::EFAST, f, n_cm)` |
| `src/sensitivity/morris.jl` | `_runSensitivity(::GlobalSensitivity.Morris, f, n_cm)` |
| `src/sensitivity/results.jl` | `SensitivityResult`, `sensitivity_S1`, `sensitivity_ST`, `_n_outputs` |
| `ext/SmoreGSAPlotsExt.jl` | The plot recipe for `SensitivityResult`; loaded when RecipesBase.jl is |
| `test/runtests.jl` | The whole test suite |
| `docs/make.jl`, `docs/journal.jl` | The site build; `journal.jl` regenerates `docs/src/dev/journal.md` |

!!! tierdev
    The package has no state and no types of its own for CM parameter sets, priors, SMs or
    profiles: all of those are SmoreBase.jl's. The CM never appears in the code. What the package adds is one function of the CM parameters, built
    from an SM and its profiles, and the plumbing to hand that function to
    GlobalSensitivity.jl.

!!! tierjournal "2026-07-02 — “cohort” became “CM param_set” in comments and documents"
    SmoreBase.jl renamed `param_set` to `cm_param_set` throughout its API. No code here
    called the renamed functions, but comments and documents said "cohort" for the same
    thing; they were changed to match, and the local variable `n_cohorts` in `sampling.jl`
    became `n_cm_param_sets`. Source: `progress.md`, session of 2026-07-02.

!!! tierjournal "2026-11-12 — progress.md removed"
    `progress.md`, the session journal at the repository root, was deleted along with the
    workflow steps in `CLAUDE.md` that kept it up to date. The one fact recorded only there
    was kept as a comment beside the plot recipe (why the attribute is `groupby`). Source:
    pull request #15.

!!! tierjournal "2026-12-07 — Documentation pass"
    The site was reorganised into tiered pages with this journal, every example was made to
    run in the build, and the README was corrected against the code (interpolation method,
    the Quick Start, the status list). The dated entries of the deleted `progress.md` were
    read back from the git history (`git show 0ccaf19^:progress.md`); most of the 2026-05 to
    2026-07 entries in this journal come from them, the others from commits and pull requests.

## The flow of one call

Follow `runSensitivity(EFAST(n_samples = 200), problem, uq, cm_sample, cm_prior)` from the call to the result.

1. `src/sensitivity/sensitivity.jl`, the `SMFitProblem` method: reads `times` and `conditions` from `problem.data` through `SmoreBase._times` and `SmoreBase._conditions`, throws if there are no times, and forwards `problem.sm`.
2. Same file, the SM method: `n_cm = length(cm_prior.distributions)`, then `_buildCMCallable`.
3. `src/sensitivity/sampling.jl`, `_buildCMCallable`:
   - fills `lb_table` and `ub_table`, `[n_cm_param_sets × n_sm_params]`, from `uq[k].profiles[i].ci_lower` and `.ci_upper`; an open side (`nothing`) takes the end of the SM prior range in `uq[k].fit_result.prior`;
   - calls `_validatePriorVsGrid(cm_sample, cm_prior)`;
   - calls `SmoreBase._buildBoundsInterpolant(cm_sample, lb_table, ub_table, interpolator)` once;
   - returns the closure `f(u)`.
4. `src/sensitivity/efast.jl`: `GlobalSensitivity.gsa(f, eFAST(...), [[0.0, 1.0], ...]; samples = n_samples)`.
5. GlobalSensitivity.jl calls `f(u)` once per CM parameter point, a point of CM parameter values where the method asks for the output (in general not one of the CM parameter sets). Inside `f`:
   - `θ_CM[i] = quantile(cm_prior.distributions[i], u[i])`;
   - `lb, ub = get_bounds(θ_CM)`;
   - `SmoreBase.sampleSMParametersInBounds(lb, ub; nSamples = n_sm_samples, rng)`, a matrix `[n_sm_params × n_sm_samples]`;
   - for each column, `outputFn(SmoreBase._evaluate(sm, times, column, conditions[1]))`;
   - the mean of those vectors is returned.
6. Back in the SM method: `_n_outputs(gsa_result)` gives the number of rows, and the `SensitivityResult` is built with `cm_prior.names` and the labels `"output_1"`, ….

!!! tierdev
    `f` is a closure over everything it needs, including `rng`. It is called serially.
    `sampleSMParametersInBounds` draws Sobol points with one random shift per call, so the
    only use of `rng` is that shift.

## Invariants

What the rest of the code, the plot recipe and the other packages of the Smore.jl family rely on.

- **`f` takes a point of the unit cube.** The CM prior is applied inside `f`. Every `_runSensitivity` method must pass the bounds `[0, 1]` for each CM parameter. Passing the prior's own bounds would apply the prior twice.
- **`uqResults[k]` belongs to row `k` of `cm_sample.params`.** Nothing checks the pairing. A wrong order gives wrong numbers without an error.
- **Index matrices are `[n_outputs × n_cm_params]` for every method.** The accessors document that layout and `ext/SmoreGSAPlotsExt.jl` assumes it.
- **`sensitivity_ST` returns `nothing` when the method has no total-order index.** The recipe tests `ST !== nothing` to decide whether to stack.
- **The grid check happens before the analysis.** `_validatePriorVsGrid` runs once in `_buildCMCallable`, so `get_bounds` is never asked for a point outside the grid and needs no check of its own.
- **Four SmoreBase.jl functions used here are internal there:** `_buildBoundsInterpolant`, `_evaluate`, `_times`, `_conditions`. A change to any of them in SmoreBase.jl breaks this package. The `[compat]` entry `SmoreBase = "0.5"` in `Project.toml` guards only against a new minor version; a 0.5.x patch release can still change these functions, and the test suite is what catches it.
- **Plots.jl is not a dependency.** RecipesBase.jl is a weak dependency and the recipe lives in the extension. There is no Makie.jl extension and one is not to be added (see the journal entry on [Plotting](../ext/plotting.md)).
- **No model-specific code.** Worked examples belong to SmoreExamples.jl.

!!! tierjournal "2026-10-29 — SmoreBase.jl 0.5 is required"
    SmoreBase.jl 0.5.0 replaced `AnalyticalSurrogateModel` and `CustomSolverSurrogateModel`
    with `CustomSurrogateModel`, which the tests here already used. Under the earlier bound
    the CI resolved SmoreBase.jl 0.4.3 and failed. The bound moved to 0.5 and this package to
    0.5.0, since it no longer works with SmoreBase.jl 0.4. Source: pull request #12.

## Tests

Run the suite from the repository root.

```
julia --project=. -e 'using Pkg; Pkg.test()'
```

!!! tierdev
    The suite is the single file `test/runtests.jl`, a flat list of `@testset` blocks that
    share the helpers and constants defined at the top of the file. There is no switch to
    run one test set on its own.

    The tests do not fit or profile anything. They build `ProfileLikelihoodResult`,
    `ProfileCurve` and `SMFitResult` by hand with SmoreBase.jl's positional constructors
    (`_make_uq`), so a change to the fields of those types in SmoreBase.jl breaks the tests
    even when `runSensitivity` still works. The plot recipe is tested through
    `RecipesBase.apply_recipe`, with no plotting backend loaded. The test set named
    "nearest-neighbor exact match" tests no nearest-neighbour code: it checks that a Morris
    run on the grid returns finite values.

!!! tierjournal "2026-11-19 — Test fixtures pass the profile settings"
    SmoreBase.jl 0.5.2 removed the three-argument `ProfileLikelihoodResult` constructor that
    two fixtures used. They now pass `ProfileLikelihood(n_points = 20)` as the fourth
    argument, matching their 20-point profiles. Test-only change. Source: pull request #16.

## Documentation

Build the site, and run the doctests, from the repository root.

```
julia --project=docs -e 'using Pkg; Pkg.develop(PackageSpec(path=pwd())); Pkg.instantiate()'
julia --project=docs docs/make.jl
```

!!! tierdev
    `docs/make.jl` includes `docs/journal.jl` first, which collects every
    `!!! tierjournal "YYYY-MM-DD — Title"` block under `docs/src` into
    `docs/src/dev/journal.md` and warns when the tier blocks of a section are out of order.
    The generated file is committed. The doctests are the `jldoctest` blocks in the
    docstrings of `src/`; they run as part of the build, and on their own in the `docs` job
    of `.github/workflows/CI.yml`. The pages' `@example` blocks run in the build too, so the
    docs environment (`docs/Project.toml`) lists SmoreBase, Distributions, Plots and Random
    next to Documenter.

    `docs/src/assets/tiers.css` and `docs/src/assets/tiers.js` implement the depth selector
    and are shared with the sites of the other Smore.jl packages. Only `architecture.md` and `journal.md`
    belong under `docs/src/dev/`: the selector hides those two from the sidebar below the
    Dev and Journal depths by matching their paths.

## Adding a sensitivity method

A method of GlobalSensitivity.jl other than EFAST and Morris needs four methods here.

| Function | File | What it must do |
|---|---|---|
| `_runSensitivity(method, f, n_cm)` | a new file under `src/sensitivity/`, included from `src/SmoreGSA.jl` | Call `GlobalSensitivity.gsa(f, method, bounds)` with the bounds `[0.0, 1.0]` for each of the `n_cm` CM parameters, and return its result |
| `_n_outputs(result)` | `src/sensitivity/results.jl` | Return the number of outputs in the GlobalSensitivity.jl result |
| `sensitivity_S1(r::SensitivityResult{<:ResultType})` | `src/sensitivity/results.jl` | Return a matrix `[n_outputs × n_cm_params]` |
| `sensitivity_ST(r::SensitivityResult{<:ResultType})` | `src/sensitivity/results.jl` | Return a matrix of the same layout, or `nothing` |

!!! tierfull
    The block below adds Sobol indices. It is written as it runs from outside the package,
    with the `SmoreGSA.` prefix; inside the package the prefix goes and each method goes into
    the file named in the table. The number of samples is fixed at 500 only to keep the
    sketch short; with it, GlobalSensitivity.jl prints a warning from QuasiMonteCarlo.jl about
    its default design matrices. The block is not run by the docs build; it was run by hand.

```julia
using SmoreGSA
import SmoreGSA.GlobalSensitivity as GS

SmoreGSA._runSensitivity(method::GS.Sobol, f, n_cm::Int) =
    GS.gsa(f, method, [[0.0, 1.0] for _ in 1:n_cm]; samples = 500)

SmoreGSA._n_outputs(r::GS.SobolResult) = size(r.S1, 1)

SmoreGSA.sensitivity_S1(r::SensitivityResult{<:GS.SobolResult}) = r.gsa_result.S1
SmoreGSA.sensitivity_ST(r::SensitivityResult{<:GS.SobolResult}) = r.gsa_result.ST

# then, with the inputs of the Sensitivity analysis page:
# result = runSensitivity(GS.Sobol(), problem, uq, cm_sample, cm_prior)
```

!!! tierdev
    These functions are internal (their names start with an underscore, or they are
    extended for a new type), so this is a change to the package, not a supported way to
    extend it from user code.

    `EFAST` is the worked case in the repository. It needed a type of its own
    (`src/sensitivity/methods.jl`) only because `gsa` wants the number of samples as a
    keyword; a method whose settings all live on the GlobalSensitivity.jl type, like
    `Morris`, needs no type. `runSensitivity` itself accepts any
    `GlobalSensitivity.GSAMethod` and needs no change.

!!! tierjournal "2026-07-02 — _runSensitivity takes the method first"
    The internal function was `_runSensitivity(f, n_cm, method)`, with the argument it
    dispatches on last. It became `_runSensitivity(method, f, n_cm)`, matching the order
    SmoreBase.jl had just given `quantifyUncertainty`. Source: `progress.md`, session of
    2026-07-02.
