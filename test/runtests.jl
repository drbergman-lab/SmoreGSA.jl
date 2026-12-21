using SmoreGSA
using SmoreBase
using Distributions
using RecipesBase
using Test
using Random

# ── helpers ────────────────────────────────────────────────────────────────────

# Two-parameter analytical SM: output = [a * exp(-b * t)]
_sm_fn(t, p, _cond) = reshape(p[1] .* exp.(-p[2] .* t), :, 1)
const _sm = CustomSurrogateModel(fn = _sm_fn)

# A ProfileLikelihoodResult for CM parameter set 1 of a one-row SMFitResult.
_plr(pcs, fit, t, method) = ProfileLikelihoodResult(
    1, fit.parameters[1, :], fit.initial_parameters[1, :], -fit.errors[1], fit.converged[1],
    fit.prior, pcs, t, method)

# Build a minimal ProfileLikelihoodResult for a given CM param_set.
function _make_uq(a_true, b_true; ci_frac=0.2, lb=[0.0, 0.0], ub=[5.0, 5.0])
    prior  = ParameterPrior(lb, ub; names=["a", "b"])
    params = [a_true b_true]
    fit    = SMFitResult(params, [0.0], params, prior, BitVector([true]), Any[nothing])
    pc_a   = ProfileCurve(1, "a", collect(range(lb[1], ub[1], 20)), zeros(20), zeros(20, 2),
                          a_true * (1 - ci_frac), a_true * (1 + ci_frac), -1.92, 0.0)
    pc_b   = ProfileCurve(2, "b", collect(range(lb[2], ub[2], 20)), zeros(20), zeros(20, 2),
                          b_true * (1 - ci_frac), b_true * (1 + ci_frac), -1.92, 0.0)
    return _plr([pc_a, pc_b], fit, collect(range(0.0, 5.0, 10)), ProfileLikelihood(n_points = 20))
end

const _t        = collect(range(0.0, 5.0, 10))
const _cm_vals  = [1.0; 2.0; 3.0; 4.0; 5.0;;]   # [5 × 1]
const _cm_sample = GridCMSample(_cm_vals)
const _uq_list  = [_make_uq(Float64(k), 0.5) for k in 1:5]
const _cm_prior = ParameterPrior([1.0], [5.0]; names=["cm_param_1"])

# ── EFAST ──────────────────────────────────────────────────────────────────────

@testset "EFAST" begin
    rng    = Random.MersenneTwister(42)
    result = runSensitivity(
        EFAST(n_samples=500), _sm, _uq_list, _cm_sample, _cm_prior;
        times = _t,
        rng   = rng,
    )

    @test result isa SensitivityResult
    @test result.method isa EFAST
    @test result.cm_parameter_names == ["cm_param_1"]
    @test result.output_labels == ["output_1"]

    S1 = sensitivity_S1(result)
    ST = sensitivity_ST(result)

    # Native layout: [n_outputs × n_cm_params] = [1 × 1]
    @test size(S1) == (1, 1)
    @test size(ST) == (1, 1)
    @test S1[1, 1] >= 0
    @test ST[1, 1] >= 0
end

# ── Morris ─────────────────────────────────────────────────────────────────────

@testset "Morris" begin
    rng    = Random.MersenneTwister(7)
    result = runSensitivity(
        Morris(num_trajectory=5), _sm, _uq_list, _cm_sample, _cm_prior;
        times = _t,
        rng   = rng,
    )

    @test result isa SensitivityResult
    @test result.method isa Morris
    @test sensitivity_ST(result) === nothing

    S1 = sensitivity_S1(result)
    @test size(S1) == (1, 1)
    @test S1[1, 1] >= 0
end

# ── multi-output outputFn ──────────────────────────────────────────────────────

@testset "custom outputFn" begin
    two_out_fn = pred -> [pred[1, 1], pred[end, 1]]

    rng    = Random.MersenneTwister(99)
    result = runSensitivity(
        EFAST(n_samples=500), _sm, _uq_list, _cm_sample, _cm_prior;
        times    = _t,
        outputFn = two_out_fn,
        rng      = rng,
    )

    S1 = sensitivity_S1(result)
    ST = sensitivity_ST(result)
    @test size(S1) == (2, 1)
    @test size(ST) == (2, 1)
    @test result.output_labels == ["output_1", "output_2"]
end

# ── CI fallback when bounds are nothing ────────────────────────────────────────

@testset "nothing CI fallback" begin
    function _make_uq_partial_ci(a_true, b_true)
        prior  = ParameterPrior([0.0, 0.0], [5.0, 5.0]; names=["a", "b"])
        params = [a_true b_true]
        fit    = SMFitResult(params, [0.0], params, prior, BitVector([true]), Any[nothing])
        pc_a   = ProfileCurve(1, "a", collect(range(0.0, 5.0, 20)), zeros(20), zeros(20, 2),
                              a_true * 0.8, a_true * 1.2, -1.92, 0.0)
        pc_b   = ProfileCurve(2, "b", collect(range(0.0, 5.0, 20)), zeros(20), zeros(20, 2),
                              nothing, nothing, -1.92, 0.0)
        return _plr([pc_a, pc_b], fit, _t, ProfileLikelihood(n_points = 20))
    end

    uq_partial = [_make_uq_partial_ci(Float64(k), 0.5) for k in 1:5]

    rng    = Random.MersenneTwister(11)
    result = runSensitivity(
        Morris(num_trajectory=5), _sm, uq_partial, _cm_sample, _cm_prior;
        times = _t,
        rng   = rng,
    )

    @test result isa SensitivityResult
    @test size(sensitivity_S1(result)) == (1, 1)
end

@testset "open CI side takes the end of the profiled range" begin
    # Prior range [0, 5] for both SM parameters, but the profile of `b` swept only [1, 3]
    # (as with `ProfileLikelihood(bounds = ...)`), and both of its CI sides are open.
    prior  = ParameterPrior([0.0, 0.0], [5.0, 5.0]; names=["a", "b"])
    params = [2.0 2.0]
    fit    = SMFitResult(params, [0.0], params, prior, BitVector([true]), Any[nothing])
    pc_a   = ProfileCurve(1, "a", collect(range(0.0, 5.0, 20)), zeros(20), zeros(20, 2),
                          1.5, 2.5, -1.92, 0.0)
    pc_b   = ProfileCurve(2, "b", collect(range(1.0, 3.0, 20)), zeros(20), zeros(20, 2),
                          nothing, nothing, -1.92, 0.0)
    uq     = _plr([pc_a, pc_b], fit, _t, ProfileLikelihood(n_points = 20))

    lb_table, ub_table = SmoreGSA._ciBoundTables([uq, uq])
    @test size(lb_table) == (2, 2)
    @test lb_table[:, 1] == [1.5, 1.5] && ub_table[:, 1] == [2.5, 2.5]
    @test lb_table[:, 2] == [1.0, 1.0] && ub_table[:, 2] == [3.0, 3.0]
end

@testset "cm_prior must have one distribution per CM parameter" begin
    two_params = ParameterPrior([1.0, 0.0], [5.0, 1.0]; names=["cm_param_1", "cm_param_2"])
    @test_throws ArgumentError runSensitivity(
        Morris(num_trajectory=5), _sm, _uq_list, _cm_sample, two_params; times = _t)
    @test_throws ArgumentError runSensitivity(
        Morris(num_trajectory=5), _sm, _uq_list, ScatteredCMSample(_cm_vals), two_params; times = _t)
end

# ── nearest-neighbor exact match ───────────────────────────────────────────────

@testset "nearest-neighbor exact match" begin
    rng    = Random.MersenneTwister(0)
    result = runSensitivity(
        Morris(num_trajectory=3), _sm, _uq_list, _cm_sample, _cm_prior;
        times        = _t,
        n_sm_samples = 4,
        rng          = rng,
    )
    @test result isa SensitivityResult
    @test all(isfinite, sensitivity_S1(result))
end

# ── SMFitProblem overload ──────────────────────────────────────────────────────

@testset "SMFitProblem overload — happy path" begin
    sm_prior = ParameterPrior([0.0, 0.0], [5.0, 5.0]; names=["a", "b"])
    data     = CMData(mean = rand(10), sd = 0.1 .* ones(10), times = _t)
    problem  = SMFitProblem(_sm, data, sm_prior)

    rng    = Random.MersenneTwister(42)
    result = runSensitivity(
        EFAST(n_samples=500), problem, _uq_list, _cm_sample, _cm_prior;
        rng = rng,
    )

    @test result isa SensitivityResult
    @test result.cm_parameter_names == ["cm_param_1"]
    @test size(sensitivity_S1(result)) == (1, 1)
    @test size(sensitivity_ST(result)) == (1, 1)
end

@testset "SMFitProblem overload — endpoint data error" begin
    sm_prior = ParameterPrior([0.0, 0.0], [5.0, 5.0]; names=["a", "b"])
    data     = CMData(mean = [1.0], sd = [0.1], variables=1)  # no time axis
    problem  = SMFitProblem(_sm, data, sm_prior)

    @test_throws ArgumentError runSensitivity(
        Morris(num_trajectory=3), problem, _uq_list, _cm_sample, _cm_prior,
    )
end

# ── Plotting recipes ───────────────────────────────────────────────────────────

# The entry of a row-matrix attribute that Plots.jl gives to series `i` of a plot call: it
# slices the matrix by series position and repeats it when it has fewer columns than series.
_sliceRow(v::AbstractMatrix, i) = v[1, mod1(i, size(v, 2))]
_sliceRow(v, i) = v

@testset "Plots — SensitivityResult (EFAST)" begin
    rng    = Random.MersenneTwister(42)
    result = runSensitivity(
        EFAST(n_samples=500), _sm, _uq_list, _cm_sample, _cm_prior;
        times = _t,
        rng   = rng,
    )

    # EFAST has ST: default show_ST=true → 2 series (S1 + ST) for 1 output
    rds = RecipesBase.apply_recipe(Dict{Symbol,Any}(), result)
    @test length(rds) == 2

    # show_ST=false → 1 series (S1 only)
    rds2 = RecipesBase.apply_recipe(Dict{Symbol,Any}(:show_ST => false), result)
    @test length(rds2) == 1
end

@testset "Plots — SensitivityResult (Morris)" begin
    rng    = Random.MersenneTwister(7)
    result = runSensitivity(
        Morris(num_trajectory=5), _sm, _uq_list, _cm_sample, _cm_prior;
        times = _t,
        rng   = rng,
    )

    # Morris has no ST → show_ST is irrelevant; always 1 series (S1)
    rds = RecipesBase.apply_recipe(Dict{Symbol,Any}(), result)
    @test length(rds) == 1

    # No ST segments: a `fillalpha` row matrix with `2n` entries gives the bars the first `n`.
    rds_a = RecipesBase.apply_recipe(Dict{Symbol,Any}(:fillalpha => [0.9 0.3]), result)
    @test _sliceRow(rds_a[1].plotattributes[:fillalpha], 1) == 0.9
end

@testset "Plots — SensitivityResult (multi-output)" begin
    two_out_fn = pred -> [pred[1, 1], pred[end, 1]]
    rng        = Random.MersenneTwister(99)
    result = runSensitivity(
        EFAST(n_samples=500), _sm, _uq_list, _cm_sample, _cm_prior;
        times    = _t,
        outputFn = two_out_fn,
        rng      = rng,
    )

    # groupby=:output (default): 1 CM parameter (1 subgroup) × (S1 + ST) = 2 series,
    # each series spanning both output clusters along x.
    rds = RecipesBase.apply_recipe(Dict{Symbol,Any}(), result)
    @test length(rds) == 2
    @test rds[1].plotattributes[:label] == "S1"   # 1 CM param → generic "S1" label

    # groupby=:parameter: 2 outputs (2 subgroups) × (S1 + ST) = 4 series, each
    # spanning the single CM-parameter cluster: the two S1 bars first, then the two
    # ST segments, which start at the S1 values and have no legend entry.
    rds_p = RecipesBase.apply_recipe(Dict{Symbol,Any}(:groupby => :parameter), result)
    @test length(rds_p) == 4
    @test rds_p[1].plotattributes[:label] == "output_1"
    @test rds_p[2].plotattributes[:label] == "output_2"
    @test [rd.plotattributes[:seriescolor] for rd in rds_p] == [1, 2, 1, 2]
    @test all(!haskey(rd.plotattributes, :fillrange) for rd in rds_p[1:2])
    @test rds_p[3].plotattributes[:fillrange] == rds_p[1].args[2]
    @test rds_p[4].plotattributes[:fillrange] == rds_p[2].args[2]
    @test all(rd.plotattributes[:label] == "" for rd in rds_p[3:4])
    @test all(rd.plotattributes[:fillalpha] == 0.45 for rd in rds_p[3:4])

    # Invalid groupby throws cleanly.
    @test_throws ArgumentError RecipesBase.apply_recipe(Dict{Symbol,Any}(:groupby => :nope), result)

    # Tick labels, axis labels and legend position are defaults.
    @test rds[1].plotattributes[:xlabel] == "Output"
    @test rds[1].plotattributes[:ylabel] == "Sensitivity index"
    @test rds[1].plotattributes[:legend] == :outertopright
    @test rds[1].plotattributes[:xticks] == (1:2, ["output_1", "output_2"])
    @test rds_p[1].plotattributes[:xlabel] == "CM Parameter"

    # An attribute passed by the caller wins over the recipe's default, in every series.
    user = Dict{Symbol,Any}(:xlabel => "x", :ylabel => "S1", :legend => :topleft,
                            :xticks => (1:2, ["early", "late"]))
    rds_u = RecipesBase.apply_recipe(copy(user), result)
    @test length(rds_u) == 2
    for rd in rds_u, (k, v) in user
        @test rd.plotattributes[k] == v
    end

    # Series attributes passed by the caller win too: colors, widths and opacity reach the
    # S1 bars and the ST segments alike. Plots.jl slices a row matrix by series index.
    style = Dict{Symbol,Any}(:groupby => :parameter, :seriescolor => [:red :blue],
                             :bar_width => 0.1, :fillalpha => 0.3, :linewidth => 2)
    rds_s = RecipesBase.apply_recipe(copy(style), result)
    @test length(rds_s) == 4
    for rd in rds_s, k in (:seriescolor, :bar_width, :fillalpha, :linewidth)
        @test rd.plotattributes[k] == style[k]
    end
    @test rds_s[3].plotattributes[:fillrange] == rds_s[1].args[2]   # the data stay

    # The `fillalpha` rule: a row matrix with `2n` entries gives the bars the first `n` and
    # the ST segments the last `n`. Plots.jl slices a row matrix by series position, so the
    # recipe must pass the matrix through unchanged and keep the S1 bars first.
    for (gb, n) in ((:output, 1), (:parameter, 2))   # 1 CM parameter, 2 outputs
        fa  = [fill(1.0, 1, n) fill(0.3, 1, n)]
        rds_a = RecipesBase.apply_recipe(Dict{Symbol,Any}(:groupby => gb, :fillalpha => fa), result)
        @test length(rds_a) == 2n
        @test all(rd.plotattributes[:fillalpha] == fa for rd in rds_a)
        @test [_sliceRow(rd.plotattributes[:fillalpha], i) for (i, rd) in enumerate(rds_a)] ==
              [fill(1.0, n); fill(0.3, n)]
        @test all(!haskey(rd.plotattributes, :fillrange) for rd in rds_a[1:n])
        @test all(haskey(rd.plotattributes, :fillrange) for rd in rds_a[n+1:2n])
        # Without the ST segments the bars take the first `n` entries.
        rds_b = RecipesBase.apply_recipe(
            Dict{Symbol,Any}(:groupby => gb, :fillalpha => fa, :show_ST => false), result)
        @test [_sliceRow(rd.plotattributes[:fillalpha], i) for (i, rd) in enumerate(rds_b)] ==
              fill(1.0, n)
    end

    # Without `fillalpha`, the bars keep the Plots.jl default and the ST segments 0.45.
    @test all(!haskey(rd.plotattributes, :fillalpha) for rd in rds_p[1:2])

    # A `label` with one entry per bar names the S1 bars; the ST segments keep no label.
    rds_l = RecipesBase.apply_recipe(
        Dict{Symbol,Any}(:groupby => :parameter, :label => ["early" "late"]), result)
    @test all(rd.plotattributes[:label] == ["early" "late"] for rd in rds_l[1:2])
    @test all(rd.plotattributes[:label] == "" for rd in rds_l[3:4])

    # A `label` with one entry per series labels the ST segments as well.
    four = ["early" "late" "early ST" "late ST"]
    rds_l4 = RecipesBase.apply_recipe(
        Dict{Symbol,Any}(:groupby => :parameter, :label => four), result)
    @test all(rd.plotattributes[:label] == four for rd in rds_l4)
end
