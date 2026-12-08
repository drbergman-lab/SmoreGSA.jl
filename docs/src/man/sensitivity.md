```@meta
CurrentModule = SmoreGSA
```

# Sensitivity analysis

Find out which CM parameters drive the output of a complex model (CM), using a fitted surrogate model (SM) in place of the CM.

!!! tierbrief
    [`runSensitivity`](@ref) takes five things: a method, the fitted problem (or its SM),
    the profile-likelihood results, the CM parameter sets, and a CM prior. It returns a
    [`SensitivityResult`](@ref).

!!! tierfull
    The analysis varies the CM parameters over their prior and attributes the variation of
    the output to each of them. It needs the output at many CM parameter points: values
    of the CM parameters that are, in general, not among the CM parameter sets the CM was
    run at. The output at such a point is not computed by the CM. It is the SM output,
    averaged over the SM parameter values that the profiles allow at that point:

    1. The method picks a point ``u`` in the unit cube, one coordinate per CM parameter.
       Each coordinate is turned into a CM parameter value through the quantile function
       of that parameter's prior distribution.
    2. The confidence interval (CI) of every SM parameter is interpolated at that CM
       parameter point from the CM parameter sets around it
       (see [CI interpolation](ci_interpolation.md)).
    3. `n_sm_samples` draws of the SM parameters are taken uniformly inside the box that
       the interpolated CIs span.
    4. The SM is evaluated at each draw, the outputs are computed, and their average is
       the output at that CM parameter point.

    The uncertainty of the SM parameters is therefore averaged out, not counted as a source
    of variation: the indices describe the CM parameters only.

## Fit and profile the SM first

Build the inputs with SmoreBase.jl: the fitted problem and one profile-likelihood result per CM parameter set.

!!! tierbrief
    The CM parameter sets must form a regular grid (a `GridCMSample`). `uq` holds one
    `ProfileLikelihoodResult` per CM parameter set, in the row order of `cm_sample.params`.

!!! tierfull
    The SM is logistic growth, ``du/dt = r\,u\,(1 - u/K)`` from ``u(0) = 10``, in closed
    form, with SM parameters `r` and `K`. The CM has two parameters, `cm_r` and `cm_K`, on a
    3 × 3 grid. So that this page runs without a real CM, the CM output is generated from
    the growth curve itself, with an SD of 5 % of the mean; with a real CM, `μ` and the SD
    are the mean and SD over replicate runs at each CM parameter set.

    Three things have to line up. The columns of `μ` (one per CM parameter set) follow the
    rows of `cm_sample.params`; when a `GridCMSample` is built from one vector per CM
    parameter, as here, the first CM parameter varies fastest. `quantifyUncertainty` without
    an index profiles every CM parameter set and returns the results in that same order.
    And the SM prior range (`sm_prior`) is where an open CI side is cut off, so it should be
    a range you are willing to sample from.

    These steps are documented in SmoreBase.jl:
    [data](https://drbergman-lab.github.io/SmoreBase.jl/stable/man/data/),
    [models](https://drbergman-lab.github.io/SmoreBase.jl/stable/man/models/),
    [fitting](https://drbergman-lab.github.io/SmoreBase.jl/stable/man/fitting/) and
    [uncertainty](https://drbergman-lab.github.io/SmoreBase.jl/stable/man/uncertainty/).

```@example gsa
using SmoreBase, SmoreGSA
using Random

growth(t, p, _) = reshape(p[2] ./ (1 .+ (p[2] / 10 - 1) .* exp.(-p[1] .* t)), :, 1)
sm = CustomSurrogateModel(fn = growth)

cm_sample = GridCMSample([0.5, 1.0, 1.5], [50.0, 100.0, 150.0]; names = ["cm_r", "cm_K"])

t = collect(0.0:0.5:6.0)
μ = reduce(hcat, [growth(t, θ, nothing) for θ in eachrow(cm_sample.params)])
data = CMData(mean = μ, sd = 0.05 .* μ, times = t, cm_param_sets = size(μ, 2))

sm_prior = ParameterPrior([0.0, 10.0], [3.0, 300.0]; names = ["r", "K"])
problem  = SMFitProblem(sm, data, sm_prior)
fit      = fitSurrogate(problem)
uq       = quantifyUncertainty(ProfileLikelihood(), problem, fit)
length(uq)
```

!!! tierdev
    `runSensitivity` reads, from each element of `uq`, `profiles[i].ci_lower`,
    `profiles[i].ci_upper` and `fit_result.prior`. It does not check that `length(uq)`
    equals the number of rows of `cm_sample.params`; a mismatch surfaces as an
    `ArgumentError` from `SmoreBase.reshapeToGrid`.

## The CM prior

Give one distribution per CM parameter; the analysis varies each CM parameter according to it.

!!! tierbrief
    The CM prior is a `ParameterPrior`. Two bounds per CM parameter give a uniform prior
    range. Its names label the result.

!!! tierfull
    The distributions are listed in the column order of `cm_sample.params`. The names in
    `cm_prior` are the ones that appear in the result; the names in `cm_sample` are not
    read, so give the same names in both to avoid confusion.

    The support of every distribution must lie within the range of the grid along that CM
    parameter, because CI bounds are not extrapolated beyond the grid. A prior that reaches
    past the grid, or one with unlimited support such as a `Normal`, throws an
    `ArgumentError` that gives the position of the CM parameter. Truncate such a distribution
    to the grid.

    For a prior that is not uniform, pass the distributions themselves. This needs
    Distributions.jl in your environment (`pkg> add Distributions`).

```@example gsa
cm_prior = ParameterPrior([0.5, 50.0], [1.5, 150.0]; names = ["cm_r", "cm_K"])
```

```@example gsa
using Distributions

cm_prior_normal = ParameterPrior(
    [truncated(Normal(1.0, 0.2), 0.5, 1.5), Uniform(50.0, 150.0)],
    ["cm_r", "cm_K"],
)
```

!!! tierdev
    The check is `_validatePriorVsGrid` in `src/sensitivity/sampling.jl`. It compares
    `minimum(dist)` and `maximum(dist)` with the first and last value of each grid axis, once,
    before the analysis starts. The number of CM parameters is taken from
    `length(cm_prior.distributions)` and is not compared with the number of columns of
    `cm_sample.params`.

!!! tierjournal "2026-05-20 — The CM prior is applied inside the function, by quantile"
    Decided: GlobalSensitivity.jl is always given the unit cube `[0, 1]` per CM parameter,
    and the function it calls turns each coordinate into a CM parameter value with
    `quantile(cm_prior.distributions[i], u[i])`. This handles a CM prior that is not uniform
    in the same way for EFAST and Morris. A consequence recorded the same day:
    `_runSensitivity` takes the number of CM parameters, not bounds, since the bounds are
    always the unit cube. Source: `progress.md`, session of 2026-05-20 (file removed from
    the repository on 2026-11-12).

## Run EFAST

Get first-order and total-order indices with [`EFAST`](@ref).

!!! tierbrief
    `n_samples` is required. Seed Julia's random number generator first if the numbers
    should repeat.

!!! tierfull
    EFAST (extended Fourier amplitude sensitivity test) splits the variance of each output
    into the share each CM parameter explains on its own (S1) and the share it is involved
    in at all, interactions included (ST).

    The cost is `n_samples × n_cm_params` CM parameter points, each of which takes
    `n_sm_samples` SM evaluations: 200 × 2 × 16 = 6400 SM evaluations in the call below. With
    two or more CM parameters, `n_samples` must be at least `4 * num_harmonics^2 + 1`, which
    is 65 for the default `num_harmonics = 4`.

```@example gsa
Random.seed!(1)
result = runSensitivity(EFAST(n_samples = 200), problem, uq, cm_sample, cm_prior)
```

!!! tierdev
    `src/sensitivity/efast.jl` calls
    `GlobalSensitivity.gsa(f, GlobalSensitivity.eFAST(num_harmonics = ...), unit_bounds; samples = n_samples)`.
    The function `f` returns a vector, so GlobalSensitivity.jl treats the problem as
    multi-output and returns matrices even for one output.

!!! tierjournal "2026-05-19 — GlobalSensitivity.jl instead of native EFAST and Morris"
    Decided: wrap GlobalSensitivity.jl. The SM can be called from Julia (the CM cannot), so
    the library's function-based interface fits, and the FFT-based index computation of
    EFAST is not reimplemented. Source: `progress.md`, session of 2026-05-19.

!!! tierjournal "2026-05-20 — Sensitivity of CM output to CM parameters, not to SM parameters"
    The first plan varied the SM parameters directly. Decided instead: the SM is a stand-in
    for the CM, and the analysis varies the CM parameters; at each CM parameter point the
    SM parameter box is looked up, sampled, and the SM output averaged. This mirrors
    `sampleFromSMProfiles.m` of the MATLAB SMoReParS code. Source: `progress.md`, session of
    2026-05-20.

!!! tierjournal "2026-07-02 — The method is the first argument"
    `runSensitivity` and the internal `_runSensitivity` both take `method` first. Reason:
    it is the argument the call dispatches on, and SmoreBase.jl's
    `quantifyUncertainty(method, problem, ...)` had just adopted the same order. The
    internal function was reordered first and the public one left alone; that was revisited
    the same day because the argument for the order applied to the public function at
    least as much. Sources: `progress.md`, two sessions of 2026-07-02; pull requests #7
    and #8.

## Run Morris

Screen the CM parameters with `Morris`, the method of elementary effects.

!!! tierbrief
    `Morris` is the method type of GlobalSensitivity.jl, re-exported. It gives one measure
    per CM parameter and no total-order index.

!!! tierfull
    The Morris method moves one CM parameter at a time along a number of trajectories and
    records the change in the output per step, the elementary effect. `sensitivity_S1`
    returns µ*, the mean absolute elementary effect. It is in the units of the output, not
    a share of variance, so it ranks CM parameters but does not sum to one.

    The steps are taken on the scale of each prior's cumulative probability, from 0 to 1,
    so µ* values of CM parameters with different ranges can be compared directly.

    The keywords of `Morris` (`num_trajectory`, `p_steps`, `relative_scale`,
    `total_num_trajectory`, `len_design_mat`) are those of
    [GlobalSensitivity.jl](https://docs.sciml.ai/GlobalSensitivity/stable/methods/morris/).
    The mean and the variance of the elementary effects are in the raw result,
    `result.gsa_result`.

```@example gsa
Random.seed!(1)
result_morris = runSensitivity(Morris(num_trajectory = 20), problem, uq, cm_sample, cm_prior)
sensitivity_S1(result_morris)
```

```@example gsa
result_morris.gsa_result.variances
```

!!! tierdev
    `src/sensitivity/morris.jl` passes the `Morris` object to `GlobalSensitivity.gsa`
    unchanged, with unit bounds. There is no SmoreGSA.jl type around it.

## Read the result

Read the indices as matrices with one row per output and one column per CM parameter.

!!! tierbrief
    [`sensitivity_S1`](@ref) and [`sensitivity_ST`](@ref) work on the result of either
    method. `sensitivity_ST` returns `nothing` for Morris.

!!! tierfull
    Row `j` belongs to `result.output_labels[j]` and column `i` to
    `result.cm_parameter_names[i]`. For EFAST, S1 and ST are shares of the output's
    variance, between 0 and 1; a total-order index well above the first-order index means
    the CM parameter acts through interactions with the others. In the example the output
    is the population at the last time, and `cm_K` explains most of its variance.

    The result of GlobalSensitivity.jl is kept whole in `result.gsa_result`.

```@example gsa
sensitivity_S1(result)
```

```@example gsa
sensitivity_ST(result)
```

```@example gsa
result.cm_parameter_names, result.output_labels
```

```@example gsa
sensitivity_ST(result_morris) === nothing
```

!!! tierjournal "2026-05-20 — No total-order index for Morris"
    Decided: no total-order index for Morris, since the method does not compute one; ST is
    `nothing` (recorded then as a field of `SensitivityResult`). Source: `progress.md`,
    session of 2026-05-20.

## Choose the outputs

Pass `outputFn` to analyse something other than the last value of each variable.

!!! tierbrief
    `outputFn` receives the SM prediction, a matrix `[n_times × n_variables]`, and returns
    a vector with one number per output.

!!! tierfull
    Each number the function returns is analysed as a separate output and gets its own row
    in the index matrices. The outputs are labelled `"output_1"`, `"output_2"`, … in the
    order the function returns them. A function that returns a single number gives one
    output.

    Below, the first output is the population at `t[5]`, which is time 2, and the second is
    the population at the last time. Early on, the growth rate matters most; by the end,
    the carrying capacity does.

```@example gsa
Random.seed!(1)
result_two = runSensitivity(
    EFAST(n_samples = 200), problem, uq, cm_sample, cm_prior;
    outputFn = pred -> [pred[5, 1], pred[end, 1]],
)
sensitivity_S1(result_two)
```

!!! tierdev
    The function is called on the prediction for the first condition only
    (`conditions[1]`). The default is `_defaultOutputFn(pred) = vec(pred[end, :])` in
    `src/sensitivity/sampling.jl`. The number of outputs is read off the result of
    GlobalSensitivity.jl after the analysis (`_n_outputs`), which is why the labels cannot
    be set from outside.

## Keyword arguments

Every keyword of [`runSensitivity`](@ref), with its default.

| Keyword | Default | Meaning |
|---|---|---|
| `times` | the times of `problem.data`; required when the SM is passed instead of the problem | Times at which the SM is evaluated |
| `conditions` | the conditions of `problem.data`; `ConditionSpec()` when the SM is passed | Conditions of the SM; only the first is used |
| `outputFn` | last value of each variable | Function from the prediction matrix to the outputs |
| `n_sm_samples` | `16` | Number of draws of the SM parameters at each CM parameter point, a point where the method asks for the output (in general not one of the CM parameter sets) |
| `interpolator` | `LinearCIInterp()` | How CI bounds are interpolated between CM parameter sets; see [CI interpolation](ci_interpolation.md) |
| `rng` | `Random.default_rng()` | Random number generator for the SM parameter draws |

!!! tierfull
    A larger `n_sm_samples` makes the average over the SM parameter box less noisy, at a
    proportional cost. The noise that is left appears as variance that no CM parameter
    explains.

    `times` need not be the times of the data. If the data have no time axis, the problem
    carries no times and `times` must be given; otherwise `runSensitivity` throws an
    `ArgumentError`.

## Get the same numbers twice

Call `Random.seed!` before `runSensitivity`.

!!! tierbrief
    The `rng` keyword alone does not make a run repeatable.

!!! tierfull
    Two things are random. The method draws the CM parameter points (a random phase for
    EFAST, random trajectories for Morris), and those draws always come from Julia's
    default random number generator. The draws of the SM parameters at each point are made
    with `rng`, which is the same default generator unless you pass another. Seeding the
    default generator covers both when `rng` is left alone.

```@example gsa
Random.seed!(7)
a = runSensitivity(EFAST(n_samples = 100), problem, uq, cm_sample, cm_prior)
Random.seed!(7)
b = runSensitivity(EFAST(n_samples = 100), problem, uq, cm_sample, cm_prior)
sensitivity_S1(a) == sensitivity_S1(b)
```

!!! tierdev
    `GlobalSensitivity.gsa` has its own `rng` keyword, and `_runSensitivity` does not pass
    one. `rng` reaches only `SmoreBase.sampleSMParametersInBounds`, which uses it for the
    random shift of its Sobol points.

!!! tierjournal "2026-06-23 — SM parameter draws go through SmoreBase.jl's public sampler"
    The box is sampled with `sampleSMParametersInBounds`, exported by SmoreBase.jl, in place
    of the internal `SmoreBase._sampleSMParams`. Source: commit `4f136ee` (version 0.2.0).

## Pass the SM instead of the problem

Call `runSensitivity` with the SM itself when the problem is not at hand.

!!! tierbrief
    This form needs `times`. Everything else is the same.

!!! tierfull
    The problem is used only for its SM, its times and its conditions; its SM prior and its
    loss are not read. The profile-likelihood results carry the SM parameter bounds. So an
    SM and saved profile-likelihood results are enough.

    The CM parameter sets can also be given as a matrix `[n_cm_param_sets × n_cm_params]`
    in either form. It is turned into a `GridCMSample` when its rows form a regular grid.

```@example gsa
Random.seed!(1)
result_sm = runSensitivity(EFAST(n_samples = 200), sm, uq, cm_sample.params, cm_prior; times = t)
sensitivity_S1(result_sm) == sensitivity_S1(result)
```

!!! tierjournal "2026-05-22 — A form of runSensitivity that takes the problem"
    Decided: add a method that takes an `SMFitProblem` and forwards to the method that
    takes the SM, which stays the implementation. Reasons: SmoreBase.jl had introduced
    `SMFitProblem` as the one object passed through fitting and profiling, and
    `runSensitivity` was the last call that still wanted the SM, the times and the
    conditions separately; keeping the SM form leaves a way in for someone who has an SM and
    saved results but not the problem. When the data have no time axis the method throws
    at once, instead of passing `nothing` on to fail obscurely further in. Source:
    `progress.md`, session of 2026-05-22; commit `8dfaa77`.
