```@meta
CurrentModule = SmoreGSA
```

# Status and limitations

The limits of SmoreGSA.jl as it stands, what happens at each of them, and which are planned work.

!!! tierbrief
    Sensitivity of complex model (CM) output to CM parameters works for EFAST and Morris on
    a grid of CM parameter sets. Most of the limits below are planned work; the last column
    says which.

## Limits and plans

| Limit | What happens now | Planned |
|---|---|---|
| The CM parameter sets must form a regular grid | `runSensitivity` throws an error for a `ScatteredCMSample`, and for a matrix whose rows are not a regular grid | Yes |
| Confidence interval (CI) bounds are interpolated linearly. Other interpolation methods, such as radial basis functions (`RBFCIInterp`), are not implemented | `runSensitivity` throws an error for any interpolator other than `LinearCIInterp()` | Yes: radial basis functions, among others |
| CI bounds are not extrapolated beyond the grid | A CM prior whose support leaves the grid throws an `ArgumentError` | No |
| One analysis covers one condition | The first condition is analysed. To analyse another, pass `conditions = ConditionSpec("name")` with that condition's label, and run once per condition | Under consideration: indices for every condition, each computed separately, by default |
| The sensitivity methods are EFAST and Morris | Any other method of GlobalSensitivity.jl throws a `MethodError` | Yes: Sobol and random balance design (RBD) first |
| Sensitivity of surrogate model (SM) output to SM parameters is not part of this package | Call GlobalSensitivity.jl on the SM directly | No |
| The shape of each profile is not used when SM parameters are drawn | The SM parameters are drawn uniformly inside the interpolated CI box | Yes |
| There is no convergence check for the number of SM parameter draws | `n_sm_samples` is a number you choose; nothing tests whether more draws would change the indices | Yes |
| Nothing is evaluated in parallel | One analysis runs serially, both over the CM parameter draws of the design and over the SM parameter draws at each of them | Yes: at both levels |

!!! tierfull
    **Designs that are not grids.** The CM has to be run on a full grid of CM parameter
    sets, and the number of sets in a grid is the product of the numbers of values per CM
    parameter.

    **Profile shape.** Drawing uniformly in the CI box treats every SM parameter value
    inside the CI as equally supported and ignores how SM parameters vary together.

!!! tierdev
    The first-condition rule is `cond_label = conditions[1]` in `_buildCMCallable`
    (`src/sensitivity/sampling.jl`). A new method needs `_runSensitivity`, `_n_outputs`,
    `sensitivity_S1` and `sensitivity_ST` methods; see
    [Architecture](../dev/architecture.md#Adding-a-sensitivity-method). `PRD.md` at the
    repository root lists the planned features under "Future"; its algorithm section
    still describes a nearest-neighbour lookup that the code does not contain.
