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

The recipe sets the series type, and gives defaults for the tick labels, the axis labels and
the legend position. Attributes passed to `plot` (`ylabel`, `legend`, `xticks`, `title`, `size`,
`ylims`, …) take precedence over those defaults.

# Examples
```julia
using Plots
plot(result)                        # result from runSensitivity; clusters by output
plot(result; groupby = :parameter)  # clusters by CM parameter
plot(result; show_ST = false)       # S1 only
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

    # `-->` gives a default: an attribute the caller passes to `plot` wins.
    seriestype := :bar
    xticks     --> (1:n_clusters, cluster_lbls)
    xlabel     --> (groupby == :output ? "Output" : "CM Parameter")
    ylabel     --> "Sensitivity index"
    legend     --> :outertopright

    bar_width_total = 0.8
    w = bar_width_total / n_sub

    for sub in 1:n_sub
        offset  = (sub - (n_sub + 1) / 2) * w
        xs      = (1:n_clusters) .+ offset
        s1_vals = [val_S1(sub, c) for c in 1:n_clusters]
        name    = n_sub > 1 ? sub_lbls[sub] : "S1"

        @series begin
            bar_width   := w
            label       := name
            seriescolor := sub
            (xs, s1_vals)
        end

        if show_ST
            st_vals = [val_ST(sub, c) for c in 1:n_clusters]
            @series begin
                bar_width   := w
                fillrange   := s1_vals
                seriescolor := sub
                fillalpha   := 0.45
                label       := ""
                (xs, st_vals)
            end
        end
    end
end

end # module
