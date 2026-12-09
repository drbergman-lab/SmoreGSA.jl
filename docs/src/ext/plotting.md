```@meta
CurrentModule = SmoreGSA
```

# Plotting

Draw a [`SensitivityResult`](@ref), the sensitivity of complex model (CM) output to each CM parameter, as a grouped bar chart with Plots.jl.

!!! tierbrief
    Load Plots.jl and call `plot(result)`. The recipe is a package extension: it becomes
    available when Plots.jl is loaded, and SmoreGSA.jl itself does not depend on Plots.jl.

!!! tierfull
    Plots.jl is installed like any other package (`pkg> add Plots`).

## A result to plot

The examples on this page plot the result of the analysis below.

!!! tierbrief
    It has two CM parameters and two outputs, the population at time 2 and at the last time.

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
nothing # hide
```

## Plot a result

Call `plot` on the result of [`runSensitivity`](@ref).

!!! tierbrief
    The result has two outputs, so the chart has two clusters.

!!! tierfull
    The chart has one cluster of bars per output and, inside a cluster, one bar per CM
    parameter. Each bar rises to the first-order measure
    (`sensitivity_S1`). For a result with total-order indices, which means EFAST, a lighter
    segment from S1 up to ST is stacked on top, so that the full height of the bar is ST.

```@example plt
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
    The recipe also gives defaults for the tick labels (the output labels or the CM
    parameter names), the axis labels (`"Output"` or `"CM Parameter"`, and
    `"Sensitivity index"`) and the legend position (outside, top right). An attribute
    passed to `plot` takes precedence over these defaults: `xticks`, `xlabel`, `ylabel`,
    `legend`. Attributes the recipe does not set, such as `title`, `size` and `ylims`, work
    as usual.

    With one bar per cluster, the legend is `S1`. Otherwise it lists the names of the bars
    within a cluster.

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
    `cluster + (k - (n + 1) / 2) * 0.8 / n`, with a default width of `0.8 / n`. The ST
    segment is a second `:bar` series with `fillrange` set to the S1 values. The
    `bar_position` attribute of Plots.jl is not used.

    The attribute is `groupby`, not `group`. Plots.jl reserves `group` for splitting series:
    RecipesPipeline.jl acts on it before any user recipe is dispatched, so
    `plot(result; group = :parameter)` throws before the recipe for `SensitivityResult` runs.

## Labels, colors and opacity

Pass the attributes of Plots.jl to `plot` to set the legend entries, the colors, the widths and the opacity of the bars.

!!! tierbrief
    A row matrix with one entry per bar, such as `label = ["rate" "capacity"]` or
    `color = [:teal :orange]`, applies to each bar and to its ST segment. For `fillalpha`,
    a row matrix with the values for the bars followed by the values for the ST segments,
    such as `[1.0 1.0 0.25 0.25]` for two bars per cluster, sets the two apart.

!!! tierfull
    The attributes of Plots.jl work as they do in any plot, and an attribute passed to
    `plot` takes precedence over the recipe's defaults: `label`, `color` (or
    `seriescolor`), `palette`, `fillalpha`, `bar_width`, `linecolor`, `linewidth` and the
    others. The recipe sets three things itself, because they are the data of the chart:
    the series type (`:bar`), the positions of the bars, and the lower end of each ST
    segment, which is the S1 value.

    With `n` bars per cluster, the S1 bars are series `1` to `n` and the ST segments series
    `n + 1` to `2n`. Plots.jl repeats a row matrix that is shorter than the number of
    series, so a matrix with `n` entries gives a bar and its ST segment the same color. A
    `label` with `n` entries names the bars and leaves the ST segments out of the legend;
    one with `2n` entries gives the ST segments legend entries of their own. By default the
    colors come from `palette`, one per bar within a cluster.

    `fillalpha` follows the same rule. A single value applies to the bars and the ST
    segments alike. A row matrix with `2n` entries gives the bars the first `n` entries and
    the ST segments the last `n`: `fillalpha = [fill(1.0, 1, n) fill(0.25, 1, n)]` draws
    solid bars with faint segments. Here `n` is the number of CM parameters for
    `groupby = :output` and the number of outputs for `groupby = :parameter`. Without ST
    segments, for a Morris result or with `show_ST = false`, the bars take the first `n`
    entries. Without `fillalpha`, the bars are opaque and the ST segments have an opacity of
    `0.45`.

    The result on this page has two CM parameters, so the example below, which clusters by
    output, passes four entries.

```@example plt
plot(result; label = ["rate" "capacity"], color = [:teal :orange],
     fillalpha = [1.0 1.0 0.25 0.25])
savefig("sensitivity_own_style.svg"); nothing # hide
```

![The same chart with the bars named rate and capacity, in teal and orange, and fainter ST segments](sensitivity_own_style.svg)

!!! tierdev
    In `ext/SmoreGSAPlotsExt.jl`, `seriestype` and the `fillrange` of the ST segments are
    set with `:=`. So is `label = ""` on the ST segments when the caller's `label` has fewer
    than `2n` entries, as described below. Every other attribute is set with `-->`, so a
    value passed to `plot` wins, `fillalpha` included. Plots.jl resolves aliases (`color`,
    `c`, `lab`, `fa`) before the recipe runs, and slices a row matrix afterwards, by the
    position of the series in the plot call; that is why the recipe emits every S1 bar
    before any ST segment.

    The ST segments are kept out of the legend by their label: a `label` passed with fewer
    than `2n` columns is replaced by `""` on the ST segments. Setting `primary = false` on
    them does not work, because the `:bar` series recipe of Plots.jl sets `primary := true`
    on the shapes it draws.

    `fillalpha` has no recipe-specific form. A row matrix with two entries, one for the bars
    and one for the ST segments, would mean the same as a matrix with one entry per bar when
    there are two bars per cluster, so the recipe leaves the slicing to Plots.jl.

## A Morris result

A Morris result has no total-order index, so the bars are plain.

!!! tierfull
    The heights are µ*, the mean absolute elementary effects, in the units of the output.
    By default the recipe labels the vertical axis "Sensitivity index" for every method;
    pass `ylabel` to say what is drawn.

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
    The four values below are what a bar chart needs, in Makie.jl or any other package:
    `S1[j, i]` and `ST[j, i]` belong to output `outputs[j]` and CM parameter
    `parameters[i]`, and `ST` is `nothing` for a Morris result.

```@example plt
S1         = sensitivity_S1(result)
ST         = sensitivity_ST(result)
parameters = result.cm_parameter_names
outputs    = result.output_labels
(S1 = S1, ST = ST, parameters = parameters, outputs = outputs)
```
