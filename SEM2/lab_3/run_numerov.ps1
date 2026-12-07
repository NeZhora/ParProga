param(
    [int]$Threads,
    [switch]$BuildOnly
)

& "$PSScriptRoot/../../run_local.ps1" -Task lab3 @PSBoundParameters
