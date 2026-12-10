param(
    [Parameter(Mandatory)][string]$Source,
    [ValidateRange(1, 2147483646)][int]$N = 10000000,
    [ValidateRange(1, 5)][int]$Scheme = 1,
    [ValidateSet('ref', '1zh', '2zh', '3zh')][string]$Variant
)

$ErrorActionPreference = 'Stop'
$sourceFile = Get-Item -LiteralPath $Source
$program = $sourceFile.BaseName
$workers = 4

$gcc = Join-Path $PSScriptRoot '.tools/mingw64/bin/gcc.exe'
if (!(Test-Path -LiteralPath $gcc -PathType Leaf)) {
    $gcc = (Get-Command gcc.exe -ErrorAction SilentlyContinue).Source
    if (!$gcc) { throw 'GCC x64 with OpenMP and POSIX threads is required. See SEM2/README.md.' }
}
$mpiPrograms = 'mpi_hello', 'mpi_harmonic', 'mpi_ring', 'transport_mpi', 'mpi_latency', 'integralMPI', 'loops_mpi'
$isMpi = $program -in $mpiPrograms
$mpiRuntimeDirectory = $null
if ($isMpi) {
    $localMpi = Join-Path $PSScriptRoot '.tools/msmpi/Library'
    if (Test-Path -LiteralPath (Join-Path $localMpi 'Include/mpi.h') -PathType Leaf) {
        $sdk = $localMpi
        $mpiLibraryDirectory = Join-Path $localMpi 'Lib'
        $mpiRuntimeDirectory = Join-Path $localMpi 'Bin'
    } else {
        $sdk = Join-Path ${env:ProgramFiles(x86)} 'Microsoft SDKs/MPI'
        $mpiLibraryDirectory = Join-Path $sdk 'Lib/x64'
    }
    $mpiInclude = if ($env:MSMPI_INC) { $env:MSMPI_INC.TrimEnd([char[]]'\/') } else { Join-Path $sdk 'Include' }
    if ($env:MSMPI_LIB64) { $mpiLibraryDirectory = $env:MSMPI_LIB64 }
    $mpiLibrary = Join-Path $mpiLibraryDirectory 'msmpi.lib'
    if (!(Test-Path -LiteralPath (Join-Path $mpiInclude 'mpi.h')) -or !(Test-Path -LiteralPath $mpiLibrary)) {
        throw 'Microsoft MPI SDK x64 is required. See SEM2/README.md.'
    }
    $launcher = if ($mpiRuntimeDirectory) { Join-Path $mpiRuntimeDirectory 'mpiexec.exe' }
    if (!$launcher -or !(Test-Path -LiteralPath $launcher -PathType Leaf)) {
        $launcher = (Get-Command mpiexec.exe -ErrorAction SilentlyContinue).Source
    }
    if (!$launcher) {
        $mpiBin = if ($env:MSMPI_BIN) { $env:MSMPI_BIN } else { Join-Path $env:ProgramFiles 'Microsoft MPI/Bin' }
        $launcher = Join-Path $mpiBin 'mpiexec.exe'
        if (!(Test-Path -LiteralPath $launcher -PathType Leaf)) {
            throw 'Microsoft MPI Runtime is required. See SEM2/README.md.'
        }
    }
}

$build = (New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot 'build-local')).FullName
$data = if ($program -in 'matmul', 'loops', 'loops_mpi', 'numerov') {
    (New-Item -ItemType Directory -Force (Join-Path $sourceFile.DirectoryName 'data')).FullName
}

function Build-Program([IO.FileInfo]$File) {
    $flags = @('-lm')
    if ($File.BaseName -in $mpiPrograms) {
        $flags += @('-I', $mpiInclude, $mpiLibrary)
    } elseif ($File.BaseName -like 'pthread_*') {
        $flags += '-pthread'
    } elseif ($File.BaseName -like 'omp_*' -or $File.BaseName -in 'matmul', 'loops', 'numerov') {
        $flags += '-fopenmp'
    }
    $exe = Join-Path $build "$($File.BaseName).exe"
    & $gcc -O2 -std=c11 -Wall -Wextra -Wpedantic $File.FullName -o $exe @flags
    if ($LASTEXITCODE -ne 0) { throw "Could not compile $($File.Name)." }
}

function Invoke-Program {
    param([string]$Name, [object[]]$Arguments = @(), [int]$Ranks = 0)
    $exe = Join-Path $build "$Name.exe"
    if ($Ranks) {
        & $launcher -n $Ranks $exe @Arguments
    } else {
        & $exe @Arguments
    }
    if ($LASTEXITCODE -ne 0) { throw "$Name exited with code $LASTEXITCODE." }
}

function Get-WorkerCounts([int]$Limit) {
    for ($count = 1; $count -lt $Limit; $count *= 2) { $count }
    $Limit
}

function Get-Sha256([string]$Path) {
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try {
        [Convert]::ToBase64String($sha256.ComputeHash([IO.File]::ReadAllBytes($Path)))
    } finally {
        $sha256.Dispose()
    }
}

function Write-Results([string]$Path, [string[]]$Rows) {
    Set-Content -LiteralPath $Path -Value $Rows -Encoding Ascii
    $Rows | ConvertFrom-Csv | Format-Table -AutoSize | Out-String -Width 160
}

function Invoke-LoopBenchmarks([string]$Backend, [string[]]$Variants) {
    $side = 5000
    $repeats = 3
    $checks = (New-Item -ItemType Directory -Force (Join-Path $data "results-$Backend")).FullName
    $suffix = if ($Variant) { "-$Variant" }
    $csv = Join-Path $data "loops-$Backend$suffix.csv"
    $rows = @(
        'variant,backend,rows,cols,workers,seconds'
        foreach ($variant in $Variants) {
            Write-Host "Running $variant ($Backend) on a ${side}x${side} grid."
            $reference = Join-Path $checks "$variant-seq.txt"
            Invoke-Program loops @($variant, 'seq', 77, 83, 1, $reference) | Out-Null
            $hash = Get-Sha256 $reference
            Invoke-Program loops @($variant, 'seq', $side, $side, $repeats)
            foreach ($count in (Get-WorkerCounts $workers)) {
                $output = Join-Path $checks "$variant-$Backend-$count.txt"
                if ($Backend -eq 'omp') {
                    $env:OMP_NUM_THREADS = $count
                    $check = Invoke-Program loops @($variant, 'omp', 77, 83, 1, $output)
                } else {
                    $check = Invoke-Program loops_mpi @($variant, 77, 83, 1, $output) -Ranks $count
                }
                if ($check.Split(',')[4] -ne "$count" -or (Get-Sha256 $output) -cne $hash) {
                    throw "Verification failed for $variant ($Backend, $count workers)."
                }
                if ($Backend -eq 'omp') {
                    Invoke-Program loops @($variant, 'omp', $side, $side, $repeats)
                } else {
                    Invoke-Program loops_mpi @($variant, $side, $side, $repeats) -Ranks $count
                }
            }
        }
    )
    Write-Host 'Sequential and parallel results matched on the 77x83 check grid.'
    Write-Results $csv $rows
    Write-Host "Verified: $csv"
}

$oldThreads = $env:OMP_NUM_THREADS
$oldPath = $env:Path
$oldDynamic = $env:OMP_DYNAMIC
$oldWait = $env:OMP_WAIT_POLICY
$oldEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $env:Path = "$(Split-Path -Parent $gcc);$oldPath"
    if ($mpiRuntimeDirectory) { $env:Path = "$mpiRuntimeDirectory;$env:Path" }
    $env:OMP_NUM_THREADS = $workers
    $env:OMP_DYNAMIC = 'FALSE'
    $env:OMP_WAIT_POLICY = 'PASSIVE'

    Build-Program $sourceFile
    switch ($program) {
        'matmul' {
            $csv = Join-Path $data 'matmul.csv'
            Invoke-Program matmul @(512, 1, 1, 64, 'ones') | Out-Null
            Write-Host 'Matrix check passed. Every entry of the 512x512 product of ones is 512.'
            $rows = @(
                'n,method,threads,seconds'
                foreach ($size in 32, 64, 128, 256, 512, 1024) {
                    Write-Host "Measuring matrix size $size."
                    Invoke-Program matmul @($size, 3, $workers, 64)
                }
            )
            Write-Results $csv $rows
            Write-Host "Verified: $csv"
        }
        'loops' {
            $variants = if ($Variant) { $Variant } else { 'ref', '2zh' }
            Invoke-LoopBenchmarks omp $variants
        }
        'loops_mpi' {
            Build-Program (Get-Item -LiteralPath (Join-Path $sourceFile.DirectoryName 'loops.c'))
            $variants = if ($Variant) { $Variant } else { 'ref', '1zh', '3zh' }
            Invoke-LoopBenchmarks mpi $variants
        }
        'numerov' {
            $csv = Join-Path $data 'numerov.csv'
            $rows = @(
                'a,threads,points_per_thread,points,h,h_sqrt_a,iterations,y_center,residual,seconds'
                foreach ($a in 100, 1000, 10000, 100000, 1000000) {
                    $minimum = [Math]::Floor(200 * [Math]::Sqrt($a)) + 2
                    $threads = [int][Math]::Max($workers, [Math]::Ceiling($minimum / 4000))
                    $points = [int][Math]::Max(400, [Math]::Ceiling($minimum / $threads))
                    $solution = Join-Path $data "numerov-$a.csv"
                    Invoke-Program numerov @($a, $points, $threads, $solution)
                }
            )
            Write-Results $csv $rows
            Write-Host "Saved: $csv"
        }
        default {
            $ranks = if ($program -eq 'mpi_latency') { 2 } elseif ($isMpi) { $workers } else { 0 }
            $programArguments = @(
                switch -Wildcard ($program) {
                    '*_harmonic' { $N }
                    'transport_seq' { $Scheme; 1000; 2000 }
                    'transport_mpi' { 1000; 2000 }
                    'integralMPI' { '1e-8' }
                }
            )
            Invoke-Program $program $programArguments -Ranks $ranks
        }
    }
} finally {
    $env:Path = $oldPath
    $env:OMP_NUM_THREADS = $oldThreads
    $env:OMP_DYNAMIC = $oldDynamic
    $env:OMP_WAIT_POLICY = $oldWait
    [Console]::OutputEncoding = $oldEncoding
}
