```@meta
CurrentModule = SmoreGSA
```

# API reference

Every name that SmoreGSA.jl exports for the sensitivity analysis of a complex model (CM) through a surrogate model (SM), grouped by what it is for.

!!! tierbrief
    Five names are defined here. Three more are re-exported from other packages, so that
    `using SmoreGSA` is enough to name them; their documentation is linked under
    [Re-exported names](@ref).

## Running an analysis

```@docs
runSensitivity
```

## Methods

!!! tierfull
    `Morris`, the other method, is the type of GlobalSensitivity.jl; see
    [Re-exported names](@ref).

```@docs
EFAST
```

## Results

```@docs
SensitivityResult
sensitivity_S1
sensitivity_ST
```

## Re-exported names

These names are exported by SmoreGSA.jl and defined elsewhere.

| Name | Defined in | What it is | Documentation |
|---|---|---|---|
| `Morris` | GlobalSensitivity.jl | The Morris method of elementary effects, a method for [`runSensitivity`](@ref) | [GlobalSensitivity.jl: Morris method](https://docs.sciml.ai/GlobalSensitivity/stable/methods/morris/) |
| `GridCMSample` | SmoreBase.jl | CM parameter sets on a regular grid; the layout [`runSensitivity`](@ref) needs | [SmoreBase.jl API reference](https://drbergman-lab.github.io/SmoreBase.jl/stable/api/) |
| `ScatteredCMSample` | SmoreBase.jl | CM parameter sets at arbitrary points; [`runSensitivity`](@ref) refuses it, see [CI interpolation](man/ci_interpolation.md) | [SmoreBase.jl API reference](https://drbergman-lab.github.io/SmoreBase.jl/stable/api/) |

!!! tierfull
    The other SmoreBase.jl names that an analysis uses are not re-exported: `ParameterPrior`,
    `ConditionSpec`, `LinearCIInterp`, `RBFCIInterp`, `CMSample`, and everything needed to
    fit and profile the SM. Load SmoreBase.jl next to SmoreGSA.jl
    (`using SmoreBase, SmoreGSA`), or load Smore.jl, which exports all of them.

!!! tierdev
    The docstrings of the re-exported names live in the packages that define them, so the
    missing-docstring check of this site (`checkdocs = :exports` in `docs/make.jl`) does not
    see them. This table is what keeps them on the page: a name added to the `export` lines
    of `src/SmoreGSA.jl` that is defined elsewhere needs a row here.

## Plot recipe

The Plots.jl recipe for [`SensitivityResult`](@ref) has no exported name; its attributes are listed on the [Plotting](ext/plotting.md) page.

## Index

```@index
```
