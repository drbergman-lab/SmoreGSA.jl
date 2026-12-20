"""
    runSensitivity(method, problem, uqResults, cm_sample, cm_prior; kwargs...) -> SensitivityResult
    runSensitivity(method, sm, uqResults, cm_sample, cm_prior; times, kwargs...) -> SensitivityResult

Run a global sensitivity analysis of complex model (CM) output with respect to the CM
parameters, with the surrogate model (SM) standing in for the CM.

`method` asks for the output at many CM parameter points, which in general are not among
the CM parameter sets the CM was run at. At each point the confidence interval (CI) bounds
of every SM parameter are interpolated from the profiled CM parameter sets, `n_sm_samples`
draws of the SM parameters are taken inside the interpolated box, the SM is evaluated at
each draw, and the outputs are averaged.

# Arguments
- `method` — [`EFAST`](@ref)`(n_samples = ...)` or `Morris(...)`. `Morris` is
  `GlobalSensitivity.Morris`, re-exported; its keywords are those of GlobalSensitivity.jl.
- `problem::SMFitProblem` or `sm::AbstractSurrogateModel` — the problem the SM was fitted
  with, or the SM alone. With `problem`, `times` and `conditions` are taken from
  `problem.data`. With `sm`, `times` must be given.
- `uqResults::Vector{<:ProfileLikelihoodResult}` — one profile-likelihood result per CM
  parameter set, in the row order of `cm_sample.params`, as returned by
  `quantifyUncertainty(ProfileLikelihood(), problem, fit)`.
- `cm_sample` — the CM parameter sets the SM was fitted at: a `GridCMSample`, or a matrix
  `[n_cm_param_sets × n_cm_params]`, which is converted with `SmoreBase.CMSample`. The sets
  must form a regular grid, because CI bounds are interpolated only on a `GridCMSample`; a
  `ScatteredCMSample` throws an error.
- `cm_prior::ParameterPrior` — one distribution per CM parameter, in the column order of
  `cm_sample.params`. The analysis varies each CM parameter according to its distribution,
  and `cm_prior.names` label the result. The support of each distribution must lie within
  the range of the grid along that CM parameter; otherwise an `ArgumentError` is thrown.

# Keyword arguments
- `times` — the times at which the SM is evaluated. Required with `sm`. With `problem` it
  defaults to the times of `problem.data`; when those data have no time axis, an
  `ArgumentError` asks for `times`.
- `conditions::ConditionSpec` — with `sm`, default `ConditionSpec()`; with `problem`, default
  the conditions of `problem.data`. Only the first condition is used.
- `outputFn` — function from the SM prediction, a matrix `[n_times × n_variables]`, to a
  vector with one number per output. Default: the value of each variable at the last time.
- `n_sm_samples::Int = 16` — number of draws of the SM parameters at each CM parameter point.
- `interpolator::AbstractCIInterpolator = LinearCIInterp()` — how CI bounds are interpolated
  between CM parameter sets: `LinearCIInterp()`, multilinear interpolation on the grid. Any
  other interpolator throws an error.
- `rng::AbstractRNG = Random.default_rng()` — random number generator for the SM parameter
  draws. The CM parameter points that `method` chooses always come from Julia's default
  generator, so call `Random.seed!` first for a repeatable result.

# Returns
A [`SensitivityResult`](@ref). Read the indices with [`sensitivity_S1`](@ref) and
[`sensitivity_ST`](@ref).

# Examples

Logistic growth as the SM, fitted on a 3 × 3 grid of CM parameter sets. The CM output is
generated from the same curve here, in place of real CM runs.

```jldoctest
julia> using SmoreBase, SmoreGSA, Random

julia> growth(t, p, _) = reshape(p[2] ./ (1 .+ (p[2] / 10 - 1) .* exp.(-p[1] .* t)), :, 1);

julia> sm = CustomSurrogateModel(fn = growth);   # SM parameters: r = p[1], K = p[2]

julia> cm_sample = GridCMSample([0.5, 1.0, 1.5], [50.0, 100.0, 150.0]; names = ["cm_r", "cm_K"]);

julia> t = collect(0.0:0.5:6.0);

julia> μ = reduce(hcat, [growth(t, θ, nothing) for θ in eachrow(cm_sample.params)]);

julia> data = CMData(mean = μ, sd = 0.05 .* μ, times = t, cm_param_sets = size(μ, 2));

julia> problem = SMFitProblem(sm, data, ParameterPrior([0.0, 10.0], [3.0, 300.0]; names = ["r", "K"]));

julia> fit = fitSurrogate(problem);

julia> uq = quantifyUncertainty(ProfileLikelihood(), problem, fit);

julia> cm_prior = ParameterPrior([0.5, 50.0], [1.5, 150.0]; names = ["cm_r", "cm_K"]);

julia> Random.seed!(1);

julia> result = runSensitivity(EFAST(n_samples = 200), problem, uq, cm_sample, cm_prior);

julia> size(sensitivity_S1(result)), size(sensitivity_ST(result))   # [n_outputs × n_cm_params]
((1, 2), (1, 2))

julia> result.cm_parameter_names[argmax(vec(sensitivity_S1(result)))]   # the most influential
"cm_K"

julia> morris = runSensitivity(Morris(num_trajectory = 10), sm, uq, cm_sample, cm_prior; times = t);

julia> size(sensitivity_S1(morris)), sensitivity_ST(morris)
((1, 2), nothing)
```

# Extended help

## Developer notes

For anyone changing SmoreGSA.jl: four methods share this docstring. The two that take a
matrix for `cm_sample` wrap it with `SmoreBase.CMSample` and forward. The `problem` method
fills in `times` and `conditions` and forwards to the `sm` method, which does the work: it
builds the function of the CM parameters in `_buildCMCallable`
(`src/sensitivity/sampling.jl`) and hands it to `_runSensitivity(method, f, n_cm)`, which
has one method per supported `method`. `problem.prior` and `problem.loss` are not read; the
SM parameter bounds come from `uqResults`.
"""
function runSensitivity(
    method    :: GlobalSensitivity.GSAMethod,
    sm        :: AbstractSurrogateModel,
    uqResults :: Vector{<:ProfileLikelihoodResult},
    cm_params :: AbstractMatrix,
    args...;
    kwargs...,
)
    return runSensitivity(method, sm, uqResults, CMSample(cm_params), args...; kwargs...)
end

function runSensitivity(
    method    :: GlobalSensitivity.GSAMethod,
    problem   :: SMFitProblem,
    uqResults :: Vector{<:ProfileLikelihoodResult},
    cm_params :: AbstractMatrix,
    args...;
    kwargs...,
)
    return runSensitivity(method, problem, uqResults, CMSample(cm_params), args...; kwargs...)
end

function runSensitivity(
    method       :: GlobalSensitivity.GSAMethod,
    problem      :: SMFitProblem,
    uqResults    :: Vector{<:ProfileLikelihoodResult},
    cm_sample    :: AbstractCMSample,
    cm_prior     :: ParameterPrior;
    times        :: Union{Nothing,AbstractVector} = SmoreBase._times(problem.data),
    conditions   :: ConditionSpec = SmoreBase._conditions(problem.data),
    kwargs...,
)
    times === nothing && throw(ArgumentError(
        "problem.data has no time axis; pass `times` as a keyword argument"
    ))
    return runSensitivity(method, problem.sm, uqResults, cm_sample, cm_prior;
                          times, conditions, kwargs...)
end

function runSensitivity(
    method       :: GlobalSensitivity.GSAMethod,
    sm           :: AbstractSurrogateModel,
    uqResults    :: Vector{<:ProfileLikelihoodResult},
    cm_sample    :: AbstractCMSample,
    cm_prior     :: ParameterPrior;
    times        :: AbstractVector,
    conditions   :: ConditionSpec       = ConditionSpec(),
    outputFn     :: Function            = _defaultOutputFn,
    n_sm_samples :: Int                 = 16,
    interpolator :: AbstractCIInterpolator = LinearCIInterp(),
    rng          :: AbstractRNG         = Random.default_rng(),
)
    _validatePriorVsSample(cm_sample, cm_prior)
    n_cm       = length(cm_prior.distributions)
    f          = _buildCMCallable(sm, uqResults, cm_sample, cm_prior, conditions, times, outputFn, n_sm_samples, rng, interpolator)
    gsa_result = _runSensitivity(method, f, n_cm)
    n_out      = _n_outputs(gsa_result)
    return SensitivityResult(method, cm_prior.names, ["output_$i" for i in 1:n_out], gsa_result)
end
