using SmoreGSA
using Documenter
using DocumenterTiers

# Plots runs headless during the build (the plotting page draws real figures).
ENV["GKSwstype"] = "100"

DocMeta.setdocmeta!(SmoreGSA, :DocTestSetup, :(using SmoreGSA); recursive=true)

makedocs(;
    modules=[SmoreGSA],
    repo=Remotes.GitHub("drbergman-lab", "SmoreGSA.jl"),   # source links need no GitHub `origin`
    authors="Daniel Bergman <danielrbergman@gmail.com> and contributors",
    sitename="SmoreGSA.jl",
    format=Documenter.HTML(;
        canonical="https://drbergman-lab.github.io/SmoreGSA.jl",
        edit_link="main",
        assets=tierAssets(@__DIR__),   # also checks the tier blocks of every page
    ),
    pages=[
        "Home" => "index.md",
        "Manual" => [
            "Sensitivity analysis" => "man/sensitivity.md",
            "CI interpolation" => "man/ci_interpolation.md",
            "Status and limitations" => "man/status.md",
        ],
        "Extensions" => [
            "Plotting" => "ext/plotting.md",
        ],
        "API reference" => "api.md",
        "Developers" => [
            "Architecture" => "dev/architecture.md",
        ],
    ],
    checkdocs=:exports,
)

deploydocs(;
    repo="github.com/drbergman-lab/SmoreGSA.jl",
    devbranch="main",
    push_preview=true,   # a pull request from a branch of this repository gets a preview site
)
