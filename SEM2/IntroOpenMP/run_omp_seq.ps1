param(
    [int]$Threads,
    [switch]$BuildOnly
)

& "$PSScriptRoot/../../run_local.ps1" -Task openmp -IntroProgram omp_sequential @PSBoundParameters
