using SmoreGSA
using Documenter

# Plots runs headless during the build (the plotting page draws real figures).
ENV["GKSwstype"] = "100"

include("journal.jl")   # regenerates docs/src/dev/journal.md, checks tier order

DocMeta.setdocmeta!(SmoreGSA, :DocTestSetup, :(using SmoreGSA); recursive=true)

makedocs(;
    modules=[SmoreGSA],
    repo=Remotes.GitHub("drbergman-lab", "SmoreGSA.jl"),   # source links need no GitHub `origin`
    authors="Daniel Bergman <danielrbergman@gmail.com> and contributors",
    sitename="SmoreGSA.jl",
    format=Documenter.HTML(;
        canonical="https://drbergman-lab.github.io/SmoreGSA.jl",
        edit_link="main",
        assets=["assets/tiers.css", "assets/tiers.js"],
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
            "Journal" => "dev/journal.md",
        ],
    ],
    checkdocs=:exports,
)

deploydocs(;
    repo="github.com/drbergman-lab/SmoreGSA.jl",
    devbranch="main",
)
