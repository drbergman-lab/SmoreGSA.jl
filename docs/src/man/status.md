```@meta
CurrentModule = SmoreGSA
```

# Status and limitations

What SmoreGSA.jl covers today, and what is planned next.

!!! tierbrief
    Sensitivity of complex model (CM) output to CM parameters works for EFAST and Morris on
    a grid of CM parameter sets. The table gives the scope of each part of an analysis
    today and what is planned for it.

## Today and planned

| Part of an analysis | Today | Planned |
|---|---|---|
| CM parameter sets | A regular grid. A `ScatteredCMSample`, or a matrix whose rows are not a regular grid, throws an error | Sets that are not on a grid |
| Interpolation of confidence interval (CI) bounds between CM parameter sets | Linear, with `LinearCIInterp()`. Any other interpolator throws an error | Other methods, radial basis functions (`RBFCIInterp`) among them |
| CM prior | Its support lies inside the grid; a prior that leaves the grid throws an `ArgumentError`, because CI bounds are not extrapolated | Extrapolation is not planned |
| Conditions | One per analysis: the first. To analyze another, pass `conditions = ConditionSpec("name")` with that condition's label, and run once per condition | Under consideration: indices for every condition, each computed separately, by default |
| Sensitivity methods | EFAST and Morris. Any other method of GlobalSensitivity.jl throws a `MethodError` | More methods, Sobol and random balance design (RBD) first |
| Sensitivity of surrogate model (SM) output to SM parameters | Call GlobalSensitivity.jl on the SM directly | Not planned in this package |
| SM parameter draws | Uniform inside the interpolated CI box | Draws that follow the shape of each profile |
| Number of SM parameter draws | `n_sm_samples`, a number you choose (16 by default) | A convergence check |
| Execution | Serial, both over the CM parameter points the method asks for and over the SM parameter draws at each point | Parallel evaluation at both levels |

!!! tierfull
    **Planning a study.** Run the CM on a full grid of CM parameter sets; the number of
    sets is the product of the numbers of values per CM parameter. Choose a CM prior whose
    support lies inside that grid.

    **SM parameter draws.** A uniform draw treats every SM parameter value inside the CI as
    equally supported and does not follow how SM parameters vary together. To see whether
    `n_sm_samples` is large enough, run the analysis again with a larger number and compare
    the indices.

!!! tierdev
    The first-condition rule is `cond_label = conditions[1]` in `_buildCMCallable`
    (`src/sensitivity/sampling.jl`). A new method needs `_runSensitivity`, `_n_outputs`,
    `sensitivity_S1` and `sensitivity_ST` methods; see
    [Architecture](../dev/architecture.md#Adding-a-sensitivity-method). The Roadmap in
    `README.md` lists the planned items. `PRD.md` differs from this page: its "Future" list
    and its nearest-neighbour algorithm section do not match the code or the plans here.
