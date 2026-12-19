# Product Requirements Document — SmoreGSA.jl

> **Purpose:** This document defines the complete feature set of SmoreGSA in behavioral terms. It is the authoritative answer to "what should this system do?" Read this at the start of any feature session to establish alignment between intent and implementation plan.

---

## Product Overview

**Vision:** SmoreGSA uses a fitted surrogate model (SM) as a fast proxy for a slow complex model (CM) to perform global sensitivity analysis (GSA) of CM outputs with respect to CM parameters. It wraps `GlobalSensitivity.jl` and provides the interpolation and sampling machinery needed to evaluate the SM at arbitrary CM parameter points.

**Target Users:** Computational modelers who have a fitted SM (from SmoreBase) and want to understand which CM parameters most strongly drive CM output variability.

**Relationship to MATLAB SMoReParS:** SmoreGSA ports and generalizes the `sampleFromSMProfiles.m` sensitivity component.

---

### Feature: Sensitivity Analysis of CM Outputs

**One-line description:** GSA of CM outputs with respect to CM parameters, using the SM as a fast CM proxy.

**Priority:** Must-have

**Behavioral specification:**
- `runSensitivity(method, sm, uqResults, cm_sample, cm_prior; times, conditions, outputFn, n_sm_samples, interpolator, rng) -> SensitivityResult`
  - `method::GlobalSensitivity.GSAMethod` — `EFAST(n_samples=...)` or `Morris(num_trajectory=...)`; leads the argument list as the dispatch/extension point for future `GlobalSensitivity.GSAMethod` subtypes, matching SmoreBase's `quantifyUncertainty(method, problem, ...)` convention
  - `sm::AbstractSurrogateModel` — the fitted surrogate model (from SmoreBase)
  - `uqResults::Vector{ProfileLikelihoodResult}` — one UQ result per CM parameter set
  - `cm_sample` — the CM parameter sets: a `GridCMSample`, or a matrix `[n_cm_param_sets × n_cm_params]` converted with `SmoreBase.CMSample`. The sets must form a regular grid; a `ScatteredCMSample` throws an error
  - `cm_prior::ParameterPrior` — CM parameter distributions/bounds for the GSA sweep; full distributions used via inverse-CDF transform. The support of each distribution must lie within the grid along that CM parameter; otherwise `ArgumentError`
  - `times::AbstractVector` — time grid for SM evaluation (required keyword)
  - `conditions::ConditionSpec` — experimental conditions (default: `ConditionSpec()`)
  - `outputFn::Function` — maps SM prediction `[n_times × n_variables]` → `Vector{Float64}`, one entry per output; default: last time point of each variable
  - `n_sm_samples::Int` — draws of the SM parameters per CM parameter point to average over SM parameter uncertainty (default: 16)
  - `interpolator::AbstractCIInterpolator` — how CI bounds are interpolated between CM parameter sets (default: `LinearCIInterp()`, the only one implemented)
  - `rng::AbstractRNG` — RNG for the SM parameter draws (default: `Random.default_rng()`); the CM parameter points chosen by the GSA method always come from Julia's default generator
- `runSensitivity(method, problem, uqResults, cm_sample, cm_prior; times, conditions, kwargs...) -> SensitivityResult`
  - Convenience overload accepting an `SMFitProblem` in place of `sm`. Derives `sm` from `problem.sm`; `times` defaults to `_times(problem.data)` and `conditions` defaults to `_conditions(problem.data)`.
  - `times` must be supplied explicitly when `problem.data` has no time axis (`_times` returns `nothing`); throws `ArgumentError` otherwise.
  - `problem.prior` (SM parameter prior) and `problem.loss` are not used — SM bounds come from `uqResults`; `cm_prior` remains a separate caller-supplied argument.
  - **Breaking change:** argument order changes (`method` now leads); previously `runSensitivity(sm_or_problem, uqResults, cm_params, cm_prior, method; ...)`.
- **Algorithm:** For each CM parameter vector `θ` that the GSA algorithm requires:
  1. Apply inverse-CDF to unit-cube input `u`: `θ_CM[i] = quantile(cm_prior.distributions[i], u[i])`
  2. Interpolate the CI bounds of every SM parameter at `θ_CM` from the CM parameter sets, multilinearly on the grid (`LinearCIInterp`); the interpolant is built once, before the analysis, from tables of the profile likelihood CI bounds, where an open CI side (`nothing`) takes the end of the profiled range on that side (the first or last profile value: `ProfileLikelihood`'s `bounds` when given, the SM prior range otherwise), as in SmoreFit.jl
  3. Draw `n_sm_samples` SM parameter vectors uniformly within the interpolated box (Sobol points with a random shift, `SmoreBase.sampleSMParametersInBounds`)
  4. Evaluate the SM at each draw, for the first condition; return the mean `outputFn` result
- `GlobalSensitivity.gsa` is called with `[[0, 1] for each CM param]` as bounds (ICDF is inside the callable).

**Types:**
- `EFAST(; n_samples, num_harmonics=4) <: GlobalSensitivity.GSAMethod` — package-defined wrapper around `GlobalSensitivity.eFAST`; `n_samples` is required (no default; `GlobalSensitivity.gsa` needs it for eFAST but it isn't a field of `GlobalSensitivity.eFAST` itself)
- `Morris` — `GlobalSensitivity.Morris`, re-exported as-is (not wrapped); accepts `num_trajectory`, `p_steps`, `total_num_trajectory`, etc. per `GlobalSensitivity.jl`
- `SensitivityResult{R}`:
  - `method::GlobalSensitivity.GSAMethod` — the GSA method used
  - `cm_parameter_names::Vector{String}` — from `cm_prior.names`
  - `output_labels::Vector{String}`
  - `gsa_result::R` — raw `GlobalSensitivity.jl` result; indices are not stored as separate fields — access via `sensitivity_S1(result)` / `sensitivity_ST(result)`, both `[n_outputs × n_cm_params]` (`sensitivity_ST` is `nothing` for Morris)

**Acceptance criteria:**
- `runSensitivity(EFAST(n_samples=100), sm, uqResults, cm_sample, cm_prior; times=t)` returns `SensitivityResult` with `size(sensitivity_S1(result)) == (n_outputs, n_cm_params)` and `sensitivity_ST(result) !== nothing`.
- `runSensitivity(Morris(num_trajectory=10), sm, uqResults, cm_sample, cm_prior; times=t)` returns `SensitivityResult` with `sensitivity_ST(result) === nothing`.
- `runSensitivity(EFAST(n_samples=100), problem, uqResults, cm_sample, cm_prior)` (no explicit `times`) returns the same result as the `sm`-first form when `problem.data` carries the same time grid.
- Calling the `problem`-first form when `problem.data` has no time axis throws `ArgumentError`.
- When a profile CI bound is `nothing`, the implementation falls back to the end of the profiled range without error.
- When `length(cm_prior.distributions)` differs from the number of CM parameters in `cm_sample` (columns of its `params`), `runSensitivity` throws `ArgumentError`.
- Custom `outputFn` returning a length-2 vector produces `size(sensitivity_S1(result)) == (2, n_cm_params)`.

**Future (not in v1):**
- CI-bound interpolation for CM parameter sets that are not on a grid.
- Interpolation methods other than linear, radial basis functions (`RBFCIInterp`) among them.
- More sensitivity methods, Sobol and random balance design (RBD) first.
- Use the shape of each profile when drawing SM parameters.
- A convergence check for the number of SM parameter draws.
- Parallel evaluation, over the CM parameter points the method asks for and over the SM parameter draws at each.
- Under consideration: indices for every condition, each computed separately, by default (v1 uses the first condition only).

---

### Feature: Plotting (RecipesBase extension)

**One-line description:** Sensitivity bar chart via the Plots/RecipesBase backend; Makie users build their own from `SensitivityResult`.

**Priority:** Should-have

**Behavioral specification:**

`RecipesBase` is a weak dependency. The Plots extension (`SmoreGSAPlotsExt`) activates when `RecipesBase` is loaded.

There is **no Makie extension** — mirrors the SmoreBase decision (see SmoreBase `PRD.md`). A baked `Makie.plot(r) -> Figure` could not be customized (legend, layout) without reaching into `fig.content` and added no capability over building the chart directly. `SensitivityResult` exposes `sensitivity_S1`/`sensitivity_ST`, `cm_parameter_names`, and `output_labels`; `docs/src/ext/plotting.md` shows how to build the chart from them.

| Type | Usage | What it shows |
|------|-------|---------------|
| `SensitivityResult` | `plot(sens_result)` | Grouped, stacked bar chart: one cluster per `groupby` category (`:output` default, or `:parameter`), one dodged bar per remaining category within each cluster; each bar is S1 (bottom, solid) with ST−S1 (top, `fillalpha=0.45` by default) stacked on it when ST is available |

**Custom attributes:**
- `groupby::Symbol = :output` — `:output` clusters by output variable (bars within a cluster = CM parameters); `:parameter` clusters by CM parameter (bars within a cluster = outputs)
- `show_ST::Bool = true` — whether to stack the ST−S1 segment on top of S1 when ST is available

**User attributes:** the recipe forces only `seriestype = :bar`, the x positions of the bars and the `fillrange` of the ST−S1 segments (the S1 values), which are the data of the chart. Every other attribute is a default that an attribute passed to `plot` replaces: tick labels, axis labels, legend position, and per bar the label, color (palette index of the bar within its cluster) and width. All S1 series come first (series `1..n` for `n` bars per cluster), then all ST−S1 series (`n+1..2n`), so a row-matrix attribute with `n` entries, which Plots.jl slices by series index, gives a bar and its segment the same value. The ST−S1 segments have no legend entry unless `label` has `2n` entries. `fillalpha` follows the same slicing: a scalar applies to bars and segments alike; a row matrix with `2n` entries gives the bars the first `n` and the segments the last `n` (`n` = number of CM parameters for `groupby = :output`, number of outputs for `groupby = :parameter`). Without `fillalpha` the bars take the Plots.jl default and the segments 0.45.

**Implementation note:** Plots.jl's `bar_position` attribute is not actually wired up for the GR backend in the installed version (present in the attribute table, absent from any drawing code) — grouping and stacking are done manually: bar x-positions are offset per subgroup within each cluster (dodge), and the ST segment is drawn as a second `:bar` series with `fillrange := s1_vals` (the bar recipe's "bottom" attribute, default 0), producing the stacked look without relying on `bar_position`.

**Testing:**
- `RecipesBase.apply_recipe(Dict{Symbol,Any}(), sens_result)` returns non-empty results; series counts, order and labels checked for both `groupby` modes
- User attributes (`xlabel`, `ylabel`, `legend`, `xticks`, `seriescolor`, `bar_width`, `fillalpha`, `linewidth`, `label`) reach the series; a `2n`-entry `fillalpha` row matrix, sliced by series position as Plots.jl does, gives the bars the first `n` entries and the ST segments the last `n`, for both `groupby` modes, with `show_ST = false` and for Morris
- Verified visually via GR-rendered PNGs (grouping and stacking both confirmed by inspection, not just series counts)

**Acceptance criteria:**
- `plot(sens_result)` produces a grouped bar chart clustered by output (default), with CM-parameter bars dodged (not overlapping/overlaid) within each cluster.
- `plot(sens_result; groupby = :parameter)` clusters by CM parameter instead, with output bars dodged within each cluster.
- Loading SmoreGSA without any plotting backend does not error.
- `plot(sens_result; label = ["a" "b"], color = [:red :blue])` names and colors each bar and its ST−S1 segment alike, with one legend entry per bar.
- `plot(sens_result; fillalpha = [1.0 1.0 0.3 0.3])`, with two bars per cluster, draws opaque bars and ST−S1 segments at 0.3.
- `docs/src/ext/plotting.md` documents the Plots recipe and shows how to build the chart from the public accessors with another plotting package.

---

## Ruled Out / Deferred

- **Sensitivity of SM output to SM parameters, and lifting such indices to CM parameters**: not planned in SmoreGSA; call `GlobalSensitivity.jl` on the SM directly.
- **Extrapolation of CI bounds beyond the CM parameter grid**: not planned; the CM prior's support must lie inside the grid.
- **`LHSSensitivity` as a formal GSA method type**: LHS-based prediction sampling is a utility (`sampleSMPredictions` in SmoreBase) for uncertainty propagation, not GSA.
- **`GlobalSensitivity.jl` inside `SmoreBase`**: Sensitivity analysis lives here (SmoreGSA). SmoreBase only provides `sampleSMPredictions` (MC, not GSA).
