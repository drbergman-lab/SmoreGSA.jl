```@meta
CurrentModule = SmoreGSA
```

# CI interpolation

Between CM parameter sets, the confidence interval (CI) bounds of each surrogate model (SM) parameter are interpolated linearly on the grid of complex model (CM) parameter sets.

!!! tierbrief
    [`runSensitivity`](@ref) uses `LinearCIInterp()` unless told otherwise, and it is the
    only interpolator that is implemented. It needs the CM parameter sets on a regular
    grid, a `GridCMSample`.

!!! tierfull
    The SM is fitted and profiled only at the CM parameter sets, but a sensitivity method
    asks for the output at CM parameter points in between. At such a point, the lower CI
    bound of each SM parameter is the multilinear interpolation of the lower bounds at the
    surrounding CM parameter sets: linear along each CM parameter, bilinear on a grid of
    two, and so on. The upper bounds are interpolated the same way, separately. At a CM
    parameter set, the interpolated bounds equal the bounds found there.

    The interpolated bounds of all SM parameters span a box, and the SM parameters are drawn
    uniformly inside it. Only the two ends of each CI are carried across the grid; the
    shape of the profile between them is not used.

    A CI side that is open has no bound to interpolate. The end of the SM prior range on
    that side is used in its place, at that CM parameter set.

    The interpolator types and the interpolation itself belong to SmoreBase.jl; see
    [CI-bound interpolation in SmoreBase.jl](https://drbergman-lab.github.io/SmoreBase.jl/stable/man/ci_interpolation/).

## What is supported

One combination of CM parameter sets and interpolator works; the others throw an error before the analysis starts.

| CM parameter sets | `interpolator` | What happens |
|---|---|---|
| `GridCMSample` | `LinearCIInterp()` (default) | Multilinear interpolation on the grid |
| `GridCMSample` | `RBFCIInterp()` | Error: not implemented |
| `ScatteredCMSample` | `LinearCIInterp()` or `RBFCIInterp()` | Error: not implemented |

!!! tierfull
    There is no interpolation for CM parameter sets that do not form a grid. A design such
    as a Latin hypercube over the CM parameters cannot be used with `runSensitivity`.
    `RBFCIInterp` is a type that SmoreBase.jl defines for radial basis function
    interpolation on such designs; no interpolation is implemented for it.

!!! tierjournal "2026-05-20 — Nearest-neighbour bounds were the design for the first version"
    Decided for the first version: take the CI bounds of the closest CM parameter set
    (Euclidean distance), with linear and RBF interpolation deferred. The same session
    records the source files as implemented. Source: `progress.md`, session of 2026-05-20.

!!! tierjournal "2026-05-21 — The first commit already interpolates linearly on a grid"
    The first commit of the code (`06c2c3a`) contains `src/sensitivity/interp.jl` with
    `LinearCIInterp` on a `GridCMSample`, an unimplemented `RBFCIInterp`, and no
    nearest-neighbour code. Why it differs from the design recorded the day before is not
    recorded.

!!! tierjournal "2026-05-22 — The interpolator types moved to SmoreBase.jl"
    `AbstractCIInterpolator`, `LinearCIInterp`, `RBFCIInterp`, the CM sample types and
    `_buildBoundsInterpolant` were deleted here and are used from SmoreBase.jl, which shares
    them with SmoreFit.jl. The direct dependency on Interpolations.jl went with them.
    Source: commit `9ebc4f4` (version 0.1.2), pull request #2.

!!! tierjournal "2026-12-07 — README and PRD still said nearest-neighbour"
    Found during the documentation pass: the README listed nearest-neighbour interpolation
    as done and linear interpolation as remaining, and `PRD.md` describes a
    nearest-neighbour algorithm. The code has interpolated linearly since the first commit.
    Checked by evaluating the interpolant halfway between two CM parameter sets: it returns
    the mean of their bounds. The README was corrected; `PRD.md` was left as it is.

## Run with the interpolator named

Pass `interpolator` to state the choice in the call.

!!! tierbrief
    The setup is the one of [Sensitivity analysis](sensitivity.md). `LinearCIInterp` comes
    from SmoreBase.jl.

```@example interp
using SmoreBase, SmoreGSA
using Random

growth(t, p, _) = reshape(p[2] ./ (1 .+ (p[2] / 10 - 1) .* exp.(-p[1] .* t)), :, 1)
sm = CustomSurrogateModel(fn = growth)

cm_sample = GridCMSample([0.5, 1.0, 1.5], [50.0, 100.0, 150.0]; names = ["cm_r", "cm_K"])

t = collect(0.0:0.5:6.0)
μ = reduce(hcat, [growth(t, θ, nothing) for θ in eachrow(cm_sample.params)])
data = CMData(mean = μ, sd = 0.05 .* μ, times = t, cm_param_sets = size(μ, 2))

problem = SMFitProblem(sm, data, ParameterPrior([0.0, 10.0], [3.0, 300.0]; names = ["r", "K"]))
uq = quantifyUncertainty(ProfileLikelihood(), problem, fitSurrogate(problem))

cm_prior = ParameterPrior([0.5, 50.0], [1.5, 150.0]; names = ["cm_r", "cm_K"])

Random.seed!(1)
result = runSensitivity(
    EFAST(n_samples = 200), problem, uq, cm_sample, cm_prior;
    interpolator = LinearCIInterp(),
)
sensitivity_S1(result)
```

!!! tierdev
    `_buildCMCallable` in `src/sensitivity/sampling.jl` tabulates the bounds as two
    matrices `[n_cm_param_sets × n_sm_params]` and calls
    `SmoreBase._buildBoundsInterpolant(cm_sample, lb_table, ub_table, interpolator)` once.
    For a `GridCMSample` with `LinearCIInterp` that returns a `SmoreBase.CIBoundsInterpolant`,
    which holds one `Interpolations.jl` gridded linear interpolant per SM parameter and per
    bound. `_buildBoundsInterpolant` is an internal function of SmoreBase.jl that this package
    calls directly; a change to its signature breaks `runSensitivity`.

    An open side is read as `something(profile.ci_lower, prior_lb)`, with `prior_lb` the
    minimum of `uq.fit_result.prior.distributions[i]`. If that SM prior distribution has
    unlimited support, the table holds an infinite value at that CM parameter set. In the
    grid cells around it, where that value has weight, the interpolated bound is infinite
    and the draws are not finite, with no error. Where its weight is zero (on the edges of
    those cells away from it, the neighbouring CM parameter sets included), the
    interpolation gives `0 * Inf = NaN`, and
    `SmoreBase.sampleSMParametersInBounds` throws an `ArgumentError` saying that an
    interpolated CI box may have crossed.

## A design that is not a grid

A `ScatteredCMSample` is refused, and so is a matrix whose rows do not form a grid.

!!! tierbrief
    The error comes before any SM evaluation.

!!! tierfull
    When the CM parameter sets are given as a matrix, `runSensitivity` turns the matrix into
    a `GridCMSample` if its rows are exactly the combinations of the distinct values in each
    column, and into a `ScatteredCMSample` otherwise, with a message saying so. A grid with
    one combination missing, or with values that differ in the last digits, is therefore
    treated as scattered and refused.

```@example interp
scattered = ScatteredCMSample(cm_sample.params; names = cm_sample.names)
try
    runSensitivity(EFAST(n_samples = 200), problem, uq, scattered, cm_prior)
catch err
    showerror(stdout, err)
end
```

!!! tierdev
    The conversion is `SmoreBase.CMSample`. The error is raised by the catch-all method of
    `SmoreBase._buildBoundsInterpolant`.

## The CM prior must stay inside the grid

A CM prior whose support reaches beyond the grid is refused: CI bounds are not extrapolated.

!!! tierbrief
    Along each CM parameter, the grid's smallest and largest values are the limits for the
    prior's support.

```@example interp
too_wide = ParameterPrior([0.4, 50.0], [1.5, 150.0]; names = ["cm_r", "cm_K"])
try
    runSensitivity(EFAST(n_samples = 200), problem, uq, cm_sample, too_wide)
catch err
    showerror(stdout, err)
end
```
