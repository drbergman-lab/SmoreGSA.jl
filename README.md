# SmoreGSA.jl

[![Stable](https://img.shields.io/badge/docs-stable-blue.svg)](https://drbergman-lab.github.io/SmoreGSA.jl/stable/)
[![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://drbergman-lab.github.io/SmoreGSA.jl/dev/)
[![Build Status](https://github.com/drbergman-lab/SmoreGSA.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/drbergman-lab/SmoreGSA.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/drbergman-lab/SmoreGSA.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/drbergman-lab/SmoreGSA.jl)

Global sensitivity analysis (GSA) for the [Smore.jl](https://github.com/drbergman-lab/Smore.jl) family of packages. SmoreGSA.jl measures how sensitive the output of a slow complex model (CM) is to each CM parameter, using a fitted surrogate model (SM) as a fast stand-in for the CM. It takes an SM that [SmoreBase.jl](https://github.com/drbergman-lab/SmoreBase.jl) has fitted and profiled at a grid of CM parameter sets, and runs the EFAST or the Morris method on it through [GlobalSensitivity.jl](https://github.com/SciML/GlobalSensitivity.jl).

It implements the SMoRe GloS framework described in [**An efficient and flexible framework for inferring global sensitivity of agent-based model parameters**](https://doi.org/10.1371/journal.pcbi.1013427).

Documentation: <https://drbergman-lab.github.io/SmoreGSA.jl/stable/>

## Installation

SmoreGSA.jl requires Julia 1.10 or later. It is registered in the [BergmanLabRegistry](https://github.com/drbergman-lab/BergmanLabRegistry), which you add once per Julia installation. In the Julia REPL, press `]` to reach the `pkg>` prompt, then run the lines below. The first line is needed only on a new Julia installation, which does not yet have Julia's General registry.

```
pkg> registry add General
pkg> registry add https://github.com/drbergman-lab/BergmanLabRegistry
pkg> add SmoreBase SmoreGSA
```

`add Smore` instead installs [Smore.jl](https://github.com/drbergman-lab/Smore.jl), which brings SmoreBase.jl, SmoreFit.jl and SmoreGSA.jl together (`using Smore` loads all three); SmoreGSA.jl can also be installed on its own, as above, with SmoreBase.jl next to it because the Quick Start below loads both. Optional packages, added the same way:

- `Plots` — activates the plot recipe for `SensitivityResult`, as in the Quick Start below.
- `Distributions` — needed to write a CM prior that is not uniform.

## Quick Start

The example fits logistic growth at nine CM parameter sets, profiles it, and asks which CM parameter drives the final population. The CM output is generated from the growth curve itself, in place of real CM runs.

```julia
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

sensitivity_S1(result)   # first-order indices, [n_outputs × n_cm_params]
sensitivity_ST(result)   # total-order indices, same layout

# Bar chart of the indices (needs Plots.jl)
using Plots
plot(result)
```

`cm_K` explains about 90 % of the variance of the final population, and `cm_r` under 10 %.

## Documentation

| To do this | Read |
|---|---|
| Run an analysis step by step, choose a method, a CM prior and the outputs | [Sensitivity analysis](https://drbergman-lab.github.io/SmoreGSA.jl/stable/man/sensitivity/) |
| Understand how confidence interval (CI) bounds are found between CM parameter sets | [CI interpolation](https://drbergman-lab.github.io/SmoreGSA.jl/stable/man/ci_interpolation/) |
| Check what is covered today and what is planned | [Status and limitations](https://drbergman-lab.github.io/SmoreGSA.jl/stable/man/status/) |
| Plot a result | [Plotting](https://drbergman-lab.github.io/SmoreGSA.jl/stable/ext/plotting/) |
| Look up a function or a type | [API reference](https://drbergman-lab.github.io/SmoreGSA.jl/stable/api/) |

## Related packages

| Package | What it does |
|---|---|
| [Smore.jl](https://github.com/drbergman-lab/Smore.jl) | Loads SmoreBase.jl, SmoreFit.jl and SmoreGSA.jl together |
| [SmoreBase.jl](https://github.com/drbergman-lab/SmoreBase.jl) | Types, SM fitting, profiling of the SM parameters |
| [SmoreFit.jl](https://github.com/drbergman-lab/SmoreFit.jl) | Posterior on CM parameters, given data |
| [SmoreExamples.jl](https://github.com/drbergman-lab/SmoreExamples.jl) | Notebooks that run the whole pipeline, sensitivity included |

---

## Roadmap

The docs page [Status and limitations](https://drbergman-lab.github.io/SmoreGSA.jl/stable/man/status/) says what the package does today in each area below.

- [ ] CI-bound interpolation for CM parameter sets that are not on a grid
- [ ] Interpolation methods other than linear, radial basis functions among them (`RBFCIInterp` exists in SmoreBase.jl as a placeholder)
- [ ] More sensitivity methods, Sobol and random balance design (RBD) first
- [ ] Use the shape of each profile when drawing SM parameters
- [ ] A convergence check for the number of SM parameter draws
- [ ] Parallel evaluation, over the CM parameter points the method asks for and over the SM parameter draws at each
- [ ] Under consideration: indices for every condition, each computed separately (`runSensitivity` analyzes one condition per call)
