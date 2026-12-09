"""
    SensitivityResult{R}

The result of [`runSensitivity`](@ref): how sensitive each output is to each CM parameter.

Read the indices with [`sensitivity_S1`](@ref) and [`sensitivity_ST`](@ref); both return a
matrix `[n_outputs × n_cm_params]` whatever the method. With Plots.jl loaded, `plot(result)`
draws the indices as a bar chart.

# Fields
- `method` — the method the analysis was run with (an [`EFAST`](@ref) or a `Morris`)
- `cm_parameter_names::Vector{String}` — the CM parameter names, taken from `cm_prior.names`;
  they label the columns of the index matrices
- `output_labels::Vector{String}` — one label per scalar output, `"output_1"`, `"output_2"`, …;
  they label the rows of the index matrices
- `gsa_result::R` — the result object of GlobalSensitivity.jl, kept whole. For `Morris` it
  also holds `means`, `variances` and `elementary_effects`; read them from this field.

The example under [`runSensitivity`](@ref) builds a `SensitivityResult` from a real analysis.

# Examples

`runSensitivity` builds the result; it is built by hand here, from a GlobalSensitivity.jl
result with made-up indices, only to show the layout.

```jldoctest
julia> import SmoreGSA.GlobalSensitivity as GS

julia> r = SensitivityResult(EFAST(n_samples = 200), ["cm_r", "cm_K"], ["output_1"],
                             GS.eFASTResult([0.1 0.8], [0.2 0.9]));

julia> r.cm_parameter_names, r.output_labels
(["cm_r", "cm_K"], ["output_1"])
```

# Extended help

## Developer notes

For anyone adding a sensitivity method: `R` is the type of the GlobalSensitivity.jl result
(`GlobalSensitivity.eFASTResult` or `GlobalSensitivity.MorrisResult`). The accessors and
`_n_outputs` dispatch on it, so a result of any other type needs its own methods of all
three.
"""
struct SensitivityResult{R}
    method              :: GlobalSensitivity.GSAMethod
    cm_parameter_names  :: Vector{String}
    output_labels       :: Vector{String}
    gsa_result          :: R
end

"""
    sensitivity_S1(result::SensitivityResult) -> Matrix{Float64}

Return the first-order sensitivity measure as a matrix `[n_outputs × n_cm_params]`:
`sensitivity_S1(result)[j, i]` belongs to the output `result.output_labels[j]` and the CM
parameter `result.cm_parameter_names[i]`.

What the numbers are depends on the method:
- [`EFAST`](@ref): the first-order index S1, the share of the output's variance that the CM
  parameter explains on its own, a number between 0 and 1.
- `Morris`: µ*, the mean absolute elementary effect (`means_star` in GlobalSensitivity.jl).
  It is not a share: it is in the units of the output.

The example under [`runSensitivity`](@ref) calls `sensitivity_S1` on a result of each method.

# Examples

A result built by hand from made-up indices (one output, two CM parameters);
`runSensitivity` builds it in practice.

```jldoctest
julia> import SmoreGSA.GlobalSensitivity as GS

julia> r = SensitivityResult(EFAST(n_samples = 200), ["cm_r", "cm_K"], ["output_1"],
                             GS.eFASTResult([0.1 0.8], [0.2 0.9]));

julia> sensitivity_S1(r)
1×2 Matrix{Float64}:
 0.1  0.8
```

# Extended help

For `Morris`, each CM parameter is stepped on the scale of its prior's cumulative
probability, from 0 to 1, not on its own scale. µ* is therefore the mean absolute change in
the output per unit of that scale, and the values of CM parameters with very different
ranges can be compared directly.
"""
sensitivity_S1(r::SensitivityResult{<:GlobalSensitivity.eFASTResult})  = r.gsa_result.S1
sensitivity_S1(r::SensitivityResult{<:GlobalSensitivity.MorrisResult}) = r.gsa_result.means_star

"""
    sensitivity_ST(result::SensitivityResult) -> Union{Matrix{Float64}, Nothing}

Return the total-order sensitivity indices as a matrix `[n_outputs × n_cm_params]`, laid out
like the matrix of [`sensitivity_S1`](@ref), or `nothing` when the method does not compute
them.

- [`EFAST`](@ref): the total-order index ST, the share of the output's variance that involves
  the CM parameter, on its own or in interaction with the others. ST is at least S1, up to
  sampling noise; a gap between the two means the CM parameter acts through interactions.
- `Morris`: `nothing`.

The example under [`runSensitivity`](@ref) calls `sensitivity_ST` on a result of each method.

# Examples

Results built by hand from made-up indices (one output, two CM parameters);
`runSensitivity` builds them in practice.

```jldoctest
julia> import SmoreGSA.GlobalSensitivity as GS

julia> r = SensitivityResult(EFAST(n_samples = 200), ["cm_r", "cm_K"], ["output_1"],
                             GS.eFASTResult([0.1 0.8], [0.2 0.9]));

julia> sensitivity_ST(r)
1×2 Matrix{Float64}:
 0.2  0.9

julia> m = SensitivityResult(Morris(), ["cm_r", "cm_K"], ["output_1"],
                             GS.MorrisResult([0.5 2.0], [0.5 2.0], [0.1 0.3], nothing));

julia> sensitivity_ST(m) === nothing
true
```
"""
sensitivity_ST(r::SensitivityResult{<:GlobalSensitivity.eFASTResult})  = r.gsa_result.ST
sensitivity_ST(r::SensitivityResult{<:GlobalSensitivity.MorrisResult}) = nothing

# Number of scalar outputs — used internally to build output_labels after GSA.
_n_outputs(r::GlobalSensitivity.eFASTResult)  = size(r.S1, 1)
_n_outputs(r::GlobalSensitivity.MorrisResult) = size(r.means_star, 1)
