```@meta
CurrentModule = SmoreGSA
```

# Status and limitations

What SmoreGSA.jl does not do yet, and what happens in each case.

!!! tierbrief
    Sensitivity of complex model (CM) output to CM parameters works for EFAST and Morris on
    a grid of CM parameter sets. The list below is what to check before planning a study
    around the package.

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
