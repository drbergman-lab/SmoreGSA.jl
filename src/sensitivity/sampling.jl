_defaultOutputFn(pred::AbstractMatrix) = vec(pred[end, :])

# CI-bound tables `[n_cm_param_sets × n_sm_params]` for every CM parameter set: row `k` is
# `SmoreBase.ciBox(uqResults[k])`, so an open CI side takes the end of the profiled range,
# the same way SmoreFit.jl fills it.
function _ciBoundTables(uqResults::Vector{<:ProfileLikelihoodResult})
    boxes = ciBox.(uqResults)
    lb_table = permutedims(reduce(hcat, first.(boxes)))
    ub_table = permutedims(reduce(hcat, last.(boxes)))
    return lb_table, ub_table
end

# Build a callable for GlobalSensitivity.gsa that uses the SM as a fast CM proxy.
#
# The returned function f(u) accepts u ∈ [0,1]^n_cm and:
#   1. Applies ICDF: θ_CM[i] = quantile(cm_prior.distributions[i], u[i])
#   2. Interpolates SM parameter CI bounds at θ_CM using the pre-built get_bounds closure
#   3. Takes n_sm_samples draws of the SM parameters within the interpolated CI box
#      (Sobol points with a random shift, via SmoreBase.sampleSMParametersInBounds)
#   4. Evaluates the SM at each draw and returns the average outputFn result
#
# This mirrors the MATLAB sampleFromSMProfiles.m logic, with nearest-neighbor replaced by
# n-linear interpolation over the CM parameter grid.
function _buildCMCallable(
    sm           :: AbstractSurrogateModel,
    uqResults    :: Vector{<:ProfileLikelihoodResult},
    cm_sample    :: AbstractCMSample,
    cm_prior     :: ParameterPrior,
    conditions   :: ConditionSpec,
    times        :: AbstractVector,
    outputFn     :: Function,
    n_sm_samples :: Int,
    rng          :: AbstractRNG,
    interp       :: AbstractCIInterpolator,
)
    cond_label  = conditions[1]   # v1: first condition only

    lb_table, ub_table = _ciBoundTables(uqResults)

    # Build the bounds interpolant once; it is reused for every GSA sample point. The CM
    # prior was checked against the grid in runSensitivity (SmoreBase.validateCMPrior).
    get_bounds = SmoreBase._buildBoundsInterpolant(cm_sample, lb_table, ub_table, interp)

    function f(u::AbstractVector)
        # 1. ICDF: unit-cube → natural CM parameter scale
        θ_CM = [quantile(cm_prior.distributions[i], u[i]) for i in eachindex(u)]

        # 2. Interpolate SM parameter CI bounds at this CM parameter point
        lb, ub = get_bounds(θ_CM)

        # 3. Sample within the SM parameter CI box — result is [n_sm_params × n_sm_samples].
        # This uses a uniform distribution on [lb, ub] for each SM parameter (product measure),
        # via SmoreBase's public box sampler (a flat profile through the shared sampler internally).
        # A richer approximation would interpolate the full profile LL curve at each CM point
        # and sample from the resulting weighted distribution (as sampleSMPredictions does for
        # a single CM param_set). That requires interpolating entire curves across the CM grid rather
        # than just the two CI scalars, and is an open research direction.
        sm_samples = sampleSMParametersInBounds(lb, ub; nSamples = n_sm_samples, rng = rng)

        # 4. Evaluate SM and accumulate outputFn across samples, then average
        out_sum = outputFn(SmoreBase._evaluate(sm, times, sm_samples[:, 1], cond_label))
        for s in 2:n_sm_samples
            out_sum = out_sum .+ outputFn(SmoreBase._evaluate(sm, times, sm_samples[:, s], cond_label))
        end

        return out_sum ./ n_sm_samples
    end

    return f
end
