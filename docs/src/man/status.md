```@meta
CurrentModule = SmoreGSA
```

# Status and limitations

What SmoreGSA.jl does today, and what it does not do yet.

!!! tierbrief
    Sensitivity of complex model (CM) output to CM parameters works for EFAST and Morris on
    a grid of CM parameter sets. The list under "Not implemented" is what to check before
    planning a study around the package.

## Implemented

| Feature | Where |
|---|---|
| Sensitivity of complex model (CM) output to CM parameters, through the surrogate model (SM) | [`runSensitivity`](@ref) |
| EFAST: first-order and total-order indices | [`EFAST`](@ref) |
| Morris: mean absolute elementary effects | `Morris`, see [Run Morris](sensitivity.md#Run-Morris) |
| Problem or SM as input; CM parameter sets as a `GridCMSample` or a matrix | [Pass the SM instead of the problem](sensitivity.md#Pass-the-SM-instead-of-the-problem) |
| CM priors that are not uniform | [The CM prior](sensitivity.md#The-CM-prior) |
| Several outputs from one analysis | [Choose the outputs](sensitivity.md#Choose-the-outputs) |
| Linear interpolation of confidence interval (CI) bounds on a grid of CM parameter sets | [CI interpolation](ci_interpolation.md) |
| Bar chart of a result with Plots.jl | [Plotting](../ext/plotting.md) |

## Not implemented

Each item below is absent from the package as it stands.

| Missing | What happens instead |
|---|---|
| CI interpolation for CM parameter sets that do not form a grid | `runSensitivity` throws an error for a `ScatteredCMSample`, and for a matrix whose rows are not a regular grid |
| Radial basis function interpolation (`RBFCIInterp`) | `runSensitivity` throws an error; `LinearCIInterp()` is the only interpolator |
| Nearest-neighbour lookup of CI bounds | There is no such option; bounds are always interpolated linearly |
| Extrapolation of CI bounds beyond the grid | A CM prior whose support leaves the grid throws an `ArgumentError` |
| Averaging over several conditions | Only the first condition is used; the others are ignored without a warning |
| Sensitivity methods other than EFAST and Morris | Any other method of GlobalSensitivity.jl throws a `MethodError` |
| Sensitivity of SM output to SM parameters, and carrying such indices over to the CM parameters | No function for either |
| Using the shape of each profile when drawing SM parameters | The SM parameters are drawn uniformly inside the interpolated CI box |
| A number of SM parameter draws that adapts to the width of the CI | `n_sm_samples` is one fixed number for the whole analysis |
| Names for the outputs | Outputs are labelled `"output_1"`, `"output_2"`, … |
| Parallel evaluation | The SM evaluations of one analysis run one after another |
| A Makie.jl recipe | Build the chart from the accessors; see [Plotting](../ext/plotting.md#Without-Plots.jl) |

!!! tierfull
    **Conditions.** If the SM was fitted to data with several conditions, the analysis
    describes the first one. To analyse another, pass `conditions = ConditionSpec("name")`
    with that condition's label, and run once per condition.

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

!!! tierjournal "2026-12-07 — Status checked against the code"
    The README's Implementation Status listed "nearest-neighbor interpolation of CI bounds"
    as completed and "richer CM parameter interpolation (linear, RBF)" as remaining. Linear
    interpolation on a grid is what the code does; RBF and nearest-neighbour are absent. It
    also described `SensitivityResult` as having `S1` and `ST`, which are functions
    (`sensitivity_S1`, `sensitivity_ST`), not fields. Both were corrected in the README. The
    rows of the two tables on the status page were checked against the code, by running the call wherever
    there is one to run.
