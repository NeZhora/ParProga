param(
    [int]$Threads,
    [switch]$Full,
    [switch]$Cuda,
    [switch]$BuildOnly
)

& "$PSScriptRoot/../../run_local.ps1" -Task lab1 @PSBoundParameters
