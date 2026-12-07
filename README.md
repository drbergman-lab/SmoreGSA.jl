# SmoreGSA

[![Stable](https://img.shields.io/badge/docs-stable-blue.svg)](https://drbergman-lab.github.io/SmoreGSA.jl/stable/)
[![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://drbergman-lab.github.io/SmoreGSA.jl/dev/)
[![Build Status](https://github.com/drbergman-lab/SmoreGSA.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/drbergman-lab/SmoreGSA.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/drbergman-lab/SmoreGSA.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/drbergman-lab/SmoreGSA.jl)

Global sensitivity analysis (GSA) for the [Smore](https://github.com/drbergman-lab/Smore.jl) surrogate modeling ecosystem. SmoreGSA uses a fitted surrogate model (SM) as a fast proxy for a slow, expensive complex model (CM) to perform GSA of CM outputs with respect to CM parameters.

Implements the SMoRe GloS framework described in [**An efficient and flexible framework for inferring global sensitivity of agent-based model parameters**](https://doi.org/10.1371/journal.pcbi.1013427).

## Installation

SmoreGSA requires Julia 1.10 or later. It is registered in the [BergmanLabRegistry](https://github.com/drbergman-lab/BergmanLabRegistry), which you add once per Julia installation together with Julia's General registry (Julia adds General by itself only when no other registry is installed). In the Julia REPL, press `]` to enter the package manager, then run:

```
pkg> registry add General
pkg> registry add https://github.com/drbergman-lab/BergmanLabRegistry
pkg> add SmoreBase SmoreGSA
```

`add Smore` instead installs [Smore.jl](https://github.com/drbergman-lab/Smore.jl), which brings SmoreBase.jl, SmoreFit.jl and SmoreGSA.jl together (`using Smore` loads all three); SmoreGSA.jl can also be installed on its own, as above, with SmoreBase.jl next to it because the Quick Start below loads both. Optional packages, added the same way:

- `Plots` — activates the plot recipe for `SensitivityResult`, as in the Quick Start below.

## Quick Start

```julia
using SmoreBase, SmoreGSA
using Distributions

# After fitting SM and running UQ (see SmoreBase):
#   problem    = SMFitProblem(sm, data, sm_prior)
#   fit        = fitSurrogate(problem, P0)          # P0 has one row per CM param_set
#   uq_results = quantifyUncertainty(ProfileLikelihood(), problem, fit)   # all CM param_sets

cm_prior = ParameterPrior(
    lower = [0.0, 0.0],
    upper = [2.0, 5.0],
    names = ["r", "K"],
)

# Pass the SMFitProblem directly; times and conditions are derived from problem.data
result = runSensitivity(EFAST(n_samples=100), problem, uq_results, cm_params, cm_prior)

# Plot sensitivity indices (Plots backend)
using Plots
plot(result)       # grouped bar chart: S1 and ST per CM parameter
```

---

## Implementation Status

> For Claude Code sessions: this section is the authoritative record of what has been built. Update it as features are completed. See [PRD.md](PRD.md) for behavioral specifications.

### Completed

- [x] `runSensitivity` — EFAST and Morris sensitivity of CM outputs to CM parameters, using SM as fast CM proxy (via `GlobalSensitivity.jl`); accepts `SMFitProblem` directly (derives `sm`, `times`, `conditions` from it)
- [x] `EFAST`, `Morris` — GSA method types
- [x] `SensitivityResult` — result type with `S1`, `ST` (Morris: `ST === nothing`), `cm_parameter_names`, `output_labels`
- [x] Nearest-neighbor interpolation of CI bounds from known CM param_sets
- [x] ICDF transform inside the callable; unit bounds passed to `GlobalSensitivity.gsa`
- [x] Plots extension (`SmoreGSAPlotsExt`) — `plot(sens_result)` grouped, stacked bar chart (`groupby = :output` default or `:parameter`; S1 stacked with ST−S1 when available); activated by loading `RecipesBase`

### Remaining

- [ ] Lift SM sensitivity to CM parameter space
- [ ] Richer CM parameter interpolation (linear, RBF) instead of nearest-neighbor
- [ ] Multi-condition averaging (`runSensitivity` v1 uses first condition only)
