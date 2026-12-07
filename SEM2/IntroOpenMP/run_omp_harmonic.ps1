param(
    [int]$Threads,
    [int]$N,
    [switch]$BuildOnly
)

& "$PSScriptRoot/../../run_local.ps1" -Task openmp -IntroProgram omp_harmonic @PSBoundParameters
