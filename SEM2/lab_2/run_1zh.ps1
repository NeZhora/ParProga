param(
    [int]$Processes,
    [switch]$Full,
    [switch]$BuildOnly
)

& "$PSScriptRoot/../../run_local.ps1" -Task lab2 -Variant 1zh @PSBoundParameters
