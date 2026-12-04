```@meta
CurrentModule = SmoreGSA
```

# SmoreGSA

Documentation for [SmoreGSA](https://github.com/drbergman-lab/SmoreGSA.jl).

## Installation

SmoreGSA requires Julia 1.10 or later. It is registered in the [BergmanLabRegistry](https://github.com/drbergman-lab/BergmanLabRegistry), which you add once per Julia installation together with Julia's General registry (Julia adds General by itself only when no other registry is installed). In the Julia REPL, press `]` to enter the package manager, then run:

```
pkg> registry add General
pkg> registry add https://github.com/drbergman-lab/BergmanLabRegistry
pkg> add SmoreBase SmoreGSA
```

`add Smore` instead installs [Smore.jl](https://github.com/drbergman-lab/Smore.jl), which brings SmoreBase.jl, SmoreFit.jl and SmoreGSA.jl together (`using Smore` loads all three); SmoreGSA.jl can also be installed on its own, as above, with [SmoreBase.jl](https://github.com/drbergman-lab/SmoreBase.jl) next to it because SmoreGSA works on SmoreBase's types (`using SmoreBase, SmoreGSA`). Optional packages, added the same way:

- `Plots` — activates the plot recipe for `SensitivityResult`; see [Plotting](plotting.md).

```@index
```

```@autodocs
Modules = [SmoreGSA]
```
