param(
    [int]$Threads,
    [int]$Processes,
    [switch]$Full,
    [switch]$BuildOnly
)

& "$PSScriptRoot/../../run_local.ps1" -Task lab2 -Variant ref @PSBoundParameters
