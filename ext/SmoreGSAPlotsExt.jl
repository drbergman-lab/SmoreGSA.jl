module SmoreGSAPlotsExt

using SmoreGSA
using SmoreBase
using RecipesBase

# ── SensitivityResult recipe ──────────────────────────────────────────────────

"""
    plot(result::SensitivityResult; groupby = :output, show_ST = true)

Plots.jl recipe: draw the sensitivity indices of `result` as a grouped bar chart.

Bars are drawn in clusters, one cluster per category of `groupby` and, within a cluster, one
bar per category of the other kind. Each bar rises to the value of `sensitivity_S1`. When the
result has total-order indices (`EFAST`) and `show_ST` is `true`, a lighter segment from S1
up to ST is stacked on top, so the full height of the bar is ST.

# Plot attributes
- `groupby::Symbol = :output` — `:output` makes one cluster per output, with one bar per CM
  parameter; `:parameter` makes one cluster per CM parameter, with one bar per output. Any
  other value throws an `ArgumentError`.
- `show_ST::Bool = true` — whether to stack the segment from S1 to ST. It has no effect on a
  `Morris` result, which has no ST.

Every other attribute passed to `plot` works as in any Plots.jl plot and takes precedence
over the recipe's defaults: the tick labels, the axis labels, the legend position, and, per
bar, the legend entry, the color (one per bar within a cluster, from `palette`) and the
width. The recipe sets the series type (`:bar`), the positions of the bars and the lower end
of each ST segment, which is the S1 value: these are the data of the chart.

The S1 bars are series `1` to `n` and the ST segments series `n + 1` to `2n`, for `n` bars
per cluster, so a row matrix with one entry per bar, such as `color = [:red :blue]`, reaches
a bar and its ST segment alike. A `label` with `n` entries names the bars; the ST segments
have a legend entry only when `label` has `2n` entries.

`fillalpha` sets the opacity. A single value applies to the bars and the ST segments alike.
A row matrix with `2n` entries gives the bars the first `n` and the ST segments the last `n`:
`fillalpha = [fill(1.0, 1, n) fill(0.3, 1, n)]` draws solid bars with faint segments. Here
`n` is the number of CM parameters for `groupby = :output` and the number of outputs for
`groupby = :parameter`. Without `fillalpha`, the ST segments have an opacity of `0.45`.

# Examples
```julia
using Plots
plot(result)                        # result from runSensitivity; clusters by output
plot(result; groupby = :parameter)  # clusters by CM parameter
plot(result; show_ST = false)       # S1 only
plot(result; label = ["growth rate" "capacity"], color = [:teal :orange])
plot(result; fillalpha = [1.0 1.0 0.2 0.2])  # 2 bars per cluster: fainter ST segments
```
"""
@recipe function f(r::SensitivityResult)
    S1 = sensitivity_S1(r)
    ST = sensitivity_ST(r)
    has_ST = ST !== nothing

    # `groupby`, not `group`: `group` is a reserved Plots/RecipesPipeline keyword (automatic
    # series splitting) and broke dispatch on `SensitivityResult` before this recipe ran.
    groupby = pop!(plotattributes, :groupby, :output)
    show_ST = pop!(plotattributes, :show_ST, true) && has_ST

    groupby in (:output, :parameter) || throw(ArgumentError(
        "groupby must be :output or :parameter, got :$groupby"
    ))

    n_out, n_cm = size(S1)
    param_names = r.cm_parameter_names
    output_lbls = r.output_labels

    # Reorient both matrices to [n_clusters × n_sub] so a single pair of
    # accessors below works for either grouping — S1/ST are natively
    # [n_out × n_cm], which is already [cluster × sub] for groupby == :output
    # and needs transposing for groupby == :parameter.
    if groupby == :output
        n_clusters, n_sub      = n_out, n_cm
        cluster_lbls, sub_lbls = output_lbls, param_names
        M1 = S1
        MT = has_ST ? ST : nothing
    else
        n_clusters, n_sub      = n_cm, n_out
        cluster_lbls, sub_lbls = param_names, output_lbls
        M1 = permutedims(S1)
        MT = has_ST ? permutedims(ST) : nothing
    end
    val_S1(sub, clus) = M1[clus, sub]
    val_ST(sub, clus) = MT[clus, sub]

    # `:=` forces a value; `-->` gives a default that an attribute passed to `plot` replaces.
    seriestype := :bar
    xticks     --> (1:n_clusters, cluster_lbls)
    xlabel     --> (groupby == :output ? "Output" : "CM Parameter")
    ylabel     --> "Sensitivity index"
    legend     --> :outertopright

    bar_width_total = 0.8
    w = bar_width_total / n_sub
    xs(sub) = (1:n_clusters) .+ (sub - (n_sub + 1) / 2) * w
    s1_vals(sub) = [val_S1(sub, c) for c in 1:n_clusters]

    # All S1 bars first, then all ST segments: Plots.jl slices a row-matrix attribute by the
    # index of the series, so `color = [:red :blue]` or `label = ["a" "b"]` with one entry
    # per bar reaches bar `sub` as series `sub` and its ST segment as series `n_sub + sub`.
    for sub in 1:n_sub
        @series begin
            bar_width   --> w
            label       --> (n_sub > 1 ? sub_lbls[sub] : "S1")
            seriescolor --> sub
            (xs(sub), s1_vals(sub))
        end
    end

    if show_ST
        # A `label` with fewer entries than series would repeat its entries on the ST segments,
        # so the segments stay out of the legend unless `label` has one entry per series.
        user_label = get(plotattributes, :label, nothing)
        label_ST   = user_label isa AbstractMatrix && size(user_label, 2) >= 2 * n_sub
        for sub in 1:n_sub
            @series begin
                fillrange   := s1_vals(sub)   # the segment runs from S1 up to ST
                bar_width   --> w
                seriescolor --> sub
                fillalpha   --> 0.45
                if label_ST
                    label --> ""
                else
                    label := ""
                end
                (xs(sub), [val_ST(sub, c) for c in 1:n_clusters])
            end
        end
    end
end

end # module
