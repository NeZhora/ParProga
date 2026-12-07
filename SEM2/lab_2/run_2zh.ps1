param(
    [int]$Threads,
    [switch]$Full,
    [switch]$BuildOnly
)

& "$PSScriptRoot/../../run_local.ps1" -Task lab2 -Variant 2zh @PSBoundParameters
