```@meta
CurrentModule = SmoreGSA
```

# Plotting

Draw a [`SensitivityResult`](@ref), the sensitivity of complex model (CM) output to each CM parameter, as a grouped bar chart with Plots.jl.

!!! tierbrief
    Load Plots.jl and call `plot(result)`. The recipe is a package extension: it becomes
    available when Plots.jl is loaded, and SmoreGSA.jl itself does not depend on Plots.jl.

!!! tierfull
    The chart has one cluster of bars per output and, inside a cluster, one bar per CM
    parameter. Each bar rises to the first-order measure
    (`sensitivity_S1`). For a result with total-order indices, which means EFAST, a lighter
    segment from S1 up to ST is stacked on top, so that the full height of the bar is ST.

    Plots.jl is installed like any other package (`pkg> add Plots`).

## Plot a result

Call `plot` on the result of [`runSensitivity`](@ref).

!!! tierbrief
    The analysis below has two outputs, the population at time 2 and at the last time, so
    the chart has two clusters.

```@example plt
using SmoreBase, SmoreGSA
using Random
using Plots

growth(t, p, _) = reshape(p[2] ./ (1 .+ (p[2] / 10 - 1) .* exp.(-p[1] .* t)), :, 1)
sm = CustomSurrogateModel(fn = growth)

cm_sample = GridCMSample([0.5, 1.0, 1.5], [50.0, 100.0, 150.0]; names = ["cm_r", "cm_K"])

t = collect(0.0:0.5:6.0)
μ = reduce(hcat, [growth(t, θ, nothing) for θ in eachrow(cm_sample.params)])
data = CMData(mean = μ, sd = 0.05 .* μ, times = t, cm_param_sets = size(μ, 2))

problem = SMFitProblem(sm, data, ParameterPrior([0.0, 10.0], [3.0, 300.0]; names = ["r", "K"]))
uq = quantifyUncertainty(ProfileLikelihood(), problem, fitSurrogate(problem))

cm_prior = ParameterPrior([0.5, 50.0], [1.5, 150.0]; names = ["cm_r", "cm_K"])

Random.seed!(1)
result = runSensitivity(
    EFAST(n_samples = 200), problem, uq, cm_sample, cm_prior;
    outputFn = pred -> [pred[5, 1], pred[end, 1]],
)

plot(result)
savefig("sensitivity_by_output.svg"); nothing # hide
```

![Bar chart with one cluster per output and one bar per CM parameter; a lighter segment on each bar reaches the total-order index](sensitivity_by_output.svg)

!!! tierdev
    The extension is `ext/SmoreGSAPlotsExt.jl`. Its trigger is RecipesBase.jl, which
    Plots.jl loads; the recipe is a RecipesBase.jl recipe on `SensitivityResult`. The test
    suite checks it with `RecipesBase.apply_recipe`, without a plotting backend.

## Attributes of the recipe

Two attributes belong to the recipe: `groupby` and `show_ST`.

| Attribute | Default | Meaning |
|---|---|---|
| `groupby` | `:output` | `:output`: one cluster per output, one bar per CM parameter. `:parameter`: one cluster per CM parameter, one bar per output. Any other value throws an `ArgumentError`. |
| `show_ST` | `true` | Whether to stack the segment from S1 to ST. No effect on a result without ST. |

!!! tierfull
    The recipe also sets the tick labels (the output labels or the CM parameter names), the
    axis labels (`"Output"` or `"CM Parameter"`, and `"Sensitivity index"`) and the legend
    position (outside, top right). Attributes passed to `plot` take precedence, so
    `title`, `size`, `ylabel`, `legend` and the rest of Plots.jl work as usual.

    When there is one bar per cluster, the legend entry reads `S1`; otherwise the entries
    are the names of the bars within a cluster.

```@example plt
plot(result; groupby = :parameter, title = "Clusters by CM parameter")
savefig("sensitivity_by_parameter.svg"); nothing # hide
```

![The same indices with one cluster per CM parameter and one bar per output](sensitivity_by_parameter.svg)

```@example plt
plot(result; show_ST = false, ylabel = "S1")
savefig("sensitivity_s1_only.svg"); nothing # hide
```

![The first-order indices alone, without the stacked segment](sensitivity_s1_only.svg)

!!! tierdev
    The bars are placed by hand: bar `k` of `n` in a cluster sits at
    `cluster + (k - (n + 1) / 2) * 0.8 / n`. The ST segment is a second `:bar` series with
    `fillrange` set to the S1 values and `fillalpha = 0.45`. The `bar_position` attribute of
    Plots.jl is not used.

!!! tierjournal "2026-07-02 — Grouped and stacked bars, placed by hand; groupby, not group"
    The recipe had drawn one series per output for S1 and one for ST, which Plots.jl
    overlaid at the same position. Decided: clusters chosen by a `groupby` attribute, bars
    offset within a cluster by hand, and the ST segment drawn with `fillrange` from S1.
    Rejected: `bar_position := :stack`, which is listed among the attributes of Plots.jl
    but is not read by the GR drawing code, so it did nothing. Rejected: the name `group`
    for the attribute, which is a reserved keyword of Plots.jl for splitting series and
    broke dispatch on `SensitivityResult` before the recipe ran. Both problems produced
    valid recipe data that only looked wrong once rendered, so the change was checked by
    rendering images, not only by counting series. Sources: `progress.md`, session of
    2026-07-02; pull request #9.

## A Morris result

A Morris result has no total-order index, so the bars are plain.

!!! tierfull
    The heights are µ*, the mean absolute elementary effects, in the units of the output.
    The recipe labels the vertical axis "Sensitivity index" for every method; pass
    `ylabel` to say what is drawn.

```@example plt
Random.seed!(1)
result_morris = runSensitivity(
    Morris(num_trajectory = 20), problem, uq, cm_sample, cm_prior;
    outputFn = pred -> [pred[5, 1], pred[end, 1]],
)

plot(result_morris; ylabel = "µ*")
savefig("sensitivity_morris.svg"); nothing # hide
```

![Bar chart of the Morris measure, plain bars without a stacked segment](sensitivity_morris.svg)

## Without Plots.jl

Build the chart yourself from the accessors when you use another plotting package.

!!! tierbrief
    Everything the recipe draws is public: two matrices and two vectors of labels.

!!! tierfull
    There is no recipe for Makie.jl. The four values below are what a bar chart needs:
    `S1[j, i]` and `ST[j, i]` belong to output `outputs[j]` and CM parameter
    `parameters[i]`, and `ST` is `nothing` for a Morris result.

```@example plt
S1         = sensitivity_S1(result)
ST         = sensitivity_ST(result)
parameters = result.cm_parameter_names
outputs    = result.output_labels
(S1 = S1, ST = ST, parameters = parameters, outputs = outputs)
```

!!! tierjournal "2026-06-24 — No Makie.jl extension"
    The package had a Makie.jl extension with one method, `Makie.plot(r::SensitivityResult)`,
    which built the figure, the axis and a legend at a fixed position. Decided: remove it,
    following the same decision in SmoreBase.jl. The figure could not be customised without
    reaching into its contents, and the method added nothing over building the chart from
    the accessors. Recorded as not to be revisited. Sources: `progress.md`, session of
    2026-06-24; commit `482466c` of 2026-07-01, pull request #6.
