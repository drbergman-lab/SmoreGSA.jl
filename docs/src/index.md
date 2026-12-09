```@meta
CurrentModule = SmoreGSA
```

# SmoreGSA.jl

Global sensitivity analysis of complex model (CM) output with respect to the CM parameters, run on a fitted surrogate model (SM) instead of the CM.

!!! tierbrief
    [`runSensitivity`](@ref) takes an SM that was fitted and profiled at a grid of CM
    parameter sets, a prior range for the CM parameters, and a method ([`EFAST`](@ref) or
    `Morris`). It returns how sensitive each output is to each CM parameter.

!!! tierfull
    A global sensitivity analysis needs the model output at thousands of parameter points.
    When one CM run takes minutes or hours, that many runs are out of reach. SmoreGSA.jl
    gets the outputs from the SM, which is cheap to evaluate. At a CM
    parameter point where the CM was never run, it interpolates the confidence interval
    (CI) of each SM parameter from the surrounding CM parameter sets, draws the SM
    parameters inside that CI box, and averages the SM output over the draws.

    The approach is the SMoRe GloS framework, described in
    [*An efficient and flexible framework for inferring global sensitivity of agent-based model parameters*](https://doi.org/10.1371/journal.pcbi.1013427).
    The sensitivity methods themselves come from
    [GlobalSensitivity.jl](https://docs.sciml.ai/GlobalSensitivity/stable/).

## Where it sits in the pipeline

CM output and data → fit the SM (SmoreBase.jl) → profile the SM parameters (SmoreBase.jl) → posterior on CM parameters (SmoreFit.jl) or sensitivity (SmoreGSA.jl).

!!! tierbrief
    SmoreGSA.jl is the last step of the sensitivity branch. Its inputs are the outputs of
    the two SmoreBase.jl steps: the fitted problem and one profile-likelihood result per CM
    parameter set.

!!! tierfull
    SmoreGSA.jl needs no data from the real world: it describes the CM itself, as seen
    through the SM. The posterior branch, [SmoreFit.jl](https://drbergman-lab.github.io/SmoreFit.jl/stable/),
    is the one that compares the CM with data. The types that carry the fits, the profiles
    and the CM parameter sets are defined in
    [SmoreBase.jl](https://drbergman-lab.github.io/SmoreBase.jl/stable/), which is why the
    examples here load both packages.

## Installation

SmoreGSA.jl requires Julia 1.10 or later. It is registered in the [BergmanLabRegistry](https://github.com/drbergman-lab/BergmanLabRegistry), which you add once per Julia installation. In the Julia REPL, press `]` to reach the `pkg>` prompt, then run the lines below. The first line is needed only on a new Julia installation, which does not yet have Julia's General registry.

```
pkg> registry add General
pkg> registry add https://github.com/drbergman-lab/BergmanLabRegistry
pkg> add SmoreBase SmoreGSA
```

`add Smore` instead installs [Smore.jl](https://github.com/drbergman-lab/Smore.jl), which brings SmoreBase.jl, SmoreFit.jl and SmoreGSA.jl together (`using Smore` loads all three); SmoreGSA.jl can also be installed on its own, as above, with [SmoreBase.jl](https://github.com/drbergman-lab/SmoreBase.jl) next to it because SmoreGSA.jl works on SmoreBase.jl's types (`using SmoreBase, SmoreGSA`). Optional packages, added the same way:

- `Plots` — activates the plot recipe for `SensitivityResult`; see [Plotting](ext/plotting.md).
- `Distributions` — needed to write a CM prior that is not uniform; see [The CM prior](man/sensitivity.md#The-CM-prior).

## First example

Fit logistic growth at nine CM parameter sets, profile it, and ask which CM parameter drives the final population.

!!! tierbrief
    The code has five parts, each under a comment. The first four are SmoreBase.jl: the SM,
    the CM parameter sets, the CM output, and the fits and profiles. The last is SmoreGSA.jl.

!!! tierfull
    The SM is logistic growth, ``du/dt = r\,u\,(1 - u/K)`` from ``u(0) = 10``, written in
    closed form. Its SM parameters are `r` and `K`. The CM has two parameters, `cm_r` and
    `cm_K`, and was run on a 3 × 3 grid of them. To keep the example free of a real CM, the
    CM output at each CM parameter set is generated from the growth curve itself, with an SD
    of 5 % of the mean.

    The result is a matrix with one row per output and one column per CM parameter. The
    output is the population at the last time, and `cm_K` explains most of its variance.
    [Sensitivity analysis](man/sensitivity.md) goes through every step.

```@example home
using SmoreBase, SmoreGSA
using Random

# The SM: logistic growth, with SM parameters r = p[1] and K = p[2].
growth(t, p, _) = reshape(p[2] ./ (1 .+ (p[2] / 10 - 1) .* exp.(-p[1] .* t)), :, 1)
sm = CustomSurrogateModel(fn = growth)

# The CM parameter sets: a 3 × 3 grid over two CM parameters.
cm_sample = GridCMSample([0.5, 1.0, 1.5], [50.0, 100.0, 150.0]; names = ["cm_r", "cm_K"])

# The CM output at each CM parameter set: mean and SD over time.
# Generated from the growth curve here, in place of real CM runs.
t = collect(0.0:0.5:6.0)
μ = reduce(hcat, [growth(t, θ, nothing) for θ in eachrow(cm_sample.params)])
data = CMData(mean = μ, sd = 0.05 .* μ, times = t, cm_param_sets = size(μ, 2))

# Fit the SM and profile its parameters at every CM parameter set.
sm_prior = ParameterPrior([0.0, 10.0], [3.0, 300.0]; names = ["r", "K"])
problem  = SMFitProblem(sm, data, sm_prior)
fit      = fitSurrogate(problem)
uq       = quantifyUncertainty(ProfileLikelihood(), problem, fit)

# Sensitivity of the final population to the two CM parameters.
cm_prior = ParameterPrior([0.5, 50.0], [1.5, 150.0]; names = ["cm_r", "cm_K"])
Random.seed!(1)
result = runSensitivity(EFAST(n_samples = 200), problem, uq, cm_sample, cm_prior)
sensitivity_S1(result)
```

## Where next

| To do this | Read |
|---|---|
| Run an analysis step by step, choose a method, a CM prior and the outputs | [Sensitivity analysis](man/sensitivity.md) |
| Understand how CI bounds are found between CM parameter sets | [CI interpolation](man/ci_interpolation.md) |
| Check what is covered today and what is planned | [Status and limitations](man/status.md) |
| Plot a result | [Plotting](ext/plotting.md) |
| Look up a function or a type | [API reference](api.md) |

## Related packages

| Package | What it does | Documentation |
|---|---|---|
| Smore.jl | Loads SmoreBase.jl, SmoreFit.jl and SmoreGSA.jl together | [Smore.jl](https://drbergman-lab.github.io/Smore.jl/stable/) |
| SmoreBase.jl | Types, SM fitting, profiling of the SM parameters | [SmoreBase.jl](https://drbergman-lab.github.io/SmoreBase.jl/stable/) |
| SmoreFit.jl | Posterior on CM parameters, given data | [SmoreFit.jl](https://drbergman-lab.github.io/SmoreFit.jl/stable/) |
| SmoreExamples.jl | Notebooks that run the whole pipeline, sensitivity included | [SmoreExamples.jl](https://drbergman-lab.github.io/SmoreExamples.jl/stable/) |
