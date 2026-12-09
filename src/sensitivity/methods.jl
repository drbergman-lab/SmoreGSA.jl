"""
    EFAST(; n_samples, num_harmonics = 4)

Extended Fourier Amplitude Sensitivity Test (eFAST), a method for [`runSensitivity`](@ref).
It gives a first-order and a total-order sensitivity index for every CM parameter.

# Keyword arguments
- `n_samples::Int` — number of CM parameter points per CM parameter (required, no default).
  A CM parameter point is a point of CM parameter values where the method asks for the
  output; in general it is not one of the CM parameter sets the CM was run at.
  One analysis asks for the output at `n_samples × n_cm_params` CM parameter points. With two
  or more CM parameters, `n_samples` must be at least `4 * num_harmonics^2 + 1`, which is 65
  for the default `num_harmonics`.
- `num_harmonics::Int = 4` — number of harmonics kept in the Fourier decomposition.

# Examples

```jldoctest
julia> EFAST(n_samples = 200)
EFAST(200, 4)

julia> EFAST(n_samples = 500, num_harmonics = 6).num_harmonics
6
```

# Extended help

## Developer notes

For anyone adding a sensitivity method: `EFAST` is a subtype of
`GlobalSensitivity.GSAMethod` that stands in for `GlobalSensitivity.eFAST`. It exists
because `GlobalSensitivity.gsa` needs the number of samples for eFAST as a keyword
(`samples`), and `GlobalSensitivity.eFAST` has no field for it; `EFAST` carries both numbers
in one object, so that `runSensitivity` takes every method the same way.
`src/sensitivity/efast.jl` unpacks it.
"""
struct EFAST <: GlobalSensitivity.GSAMethod
    n_samples     :: Int
    num_harmonics :: Int
end
EFAST(; n_samples::Int, num_harmonics::Int = 4) = EFAST(n_samples, num_harmonics)
