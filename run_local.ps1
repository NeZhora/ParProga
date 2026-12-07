param(
    [ValidateSet('all', 'sem1', 'sem2', 'mpi', 'pthreads', 'transport', 'integral', 'openmp', 'lab1', 'lab2', 'lab3')]
    [string]$Task = 'sem2',
    [ValidateRange(1, 256)][int]$Threads = 4,
    [ValidateRange(1, 256)][int]$Processes = 4,
    [switch]$Full,
    [switch]$Cuda,
    [switch]$BuildOnly,
    [ValidateSet('all', 'omp_hello', 'omp_harmonic', 'omp_sequential')][string]$IntroProgram = 'all',
    [ValidateRange(1, 2147483646)][int]$N = 10000000,
    [ValidateSet('all', 'ref', '1zh', '2zh', '3zh')][string]$Variant = 'all'
)

$ErrorActionPreference = 'Stop'
$folders = [ordered]@{
    mpi       = 'SEM1/IntroMPI'
    pthreads  = 'SEM1/IntroPThreads'
    transport = 'SEM1/lab_1'
    integral  = 'SEM1/lab_2'
    openmp    = 'SEM2/IntroOpenMP'
    lab1      = 'SEM2/lab_1'
    lab2      = 'SEM2/lab_2'
    lab3      = 'SEM2/lab_3'
}
$selected = switch ($Task) {
    'all'  { $folders.Keys }
    'sem1' { 'mpi', 'pthreads', 'transport', 'integral' }
    'sem2' { 'openmp', 'lab1', 'lab2', 'lab3' }
    default { $Task }
}

$gcc = (Get-Command gcc.exe).Source
$mpiPrograms = 'mpi_hello', 'mpi_harmonic', 'mpi_ring', 'transport_mpi', 'mpi_latency', 'integralMPI', 'loops_mpi'
$needsLoopMpi = 'lab2' -in $selected -and $Variant -ne '2zh'
if ($needsLoopMpi -or ($selected | Where-Object { $_ -in 'mpi', 'transport', 'integral' })) {
    if (!$env:MSMPI_INC -or !$env:MSMPI_LIB64) {
        throw 'Set MSMPI_INC and MSMPI_LIB64 to the Microsoft MPI SDK directories.'
    }
    $mpiInclude = $env:MSMPI_INC.TrimEnd([char[]]'\/')
    $mpiLibrary = Join-Path $env:MSMPI_LIB64 'msmpi.lib'
    if (!(Test-Path -LiteralPath (Join-Path $mpiInclude 'mpi.h')) -or !(Test-Path -LiteralPath $mpiLibrary)) {
        throw 'Microsoft MPI SDK headers or the x64 msmpi.lib were not found.'
    }
    if (!$BuildOnly) { $launcher = (Get-Command mpiexec.exe).Source }
}

$build = (New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot 'build-local')).FullName
$matrixProgram = 'matmul'
if ($Cuda) {
    if ('lab1' -notin $selected) { throw '-Cuda requires a task that includes lab1.' }
    $sdk = Join-Path $build 'cuda-sdk/nvidia'
    $nvrtc = Join-Path $sdk 'cuda_nvrtc/bin/nvrtc64_120_0.dll'
    $cudaHeaders = Join-Path $sdk 'cuda_runtime/include'
    $cudaLibrary = Join-Path $sdk 'cuda_runtime/lib/x64/cuda.lib'
    $cudaDriver = Join-Path ([Environment]::SystemDirectory) 'nvcuda.dll'
    if (!(Test-Path -LiteralPath $nvrtc) -or !(Test-Path -LiteralPath $cudaLibrary) -or
        !(Test-Path -LiteralPath (Join-Path $cudaHeaders 'cuda.h'))) {
        throw 'Install the NVIDIA CUDA packages using the command in SEM2/lab_1/README.md.'
    }
    if (!(Test-Path -LiteralPath $cudaDriver)) { throw 'The NVIDIA CUDA driver was not found.' }

    $cudaSource = Join-Path $PSScriptRoot 'SEM2/lab_1/cuda'
    & python (Join-Path $cudaSource 'compile_kernel.py') $nvrtc (Join-Path $build 'matmul_ptx.h')
    if ($LASTEXITCODE -ne 0) { throw 'Could not compile the CUDA kernel.' }
    $cudaFlags = @('-DMATMUL_CUDA', '-I', $cudaHeaders, '-I', $build,
        (Join-Path $cudaSource 'matmul_cuda.c'), $cudaLibrary)
    $matrixProgram = 'matmul_cuda'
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

function Invoke-LoopBenchmarks([string]$Backend, [string[]]$Variants, [int]$Limit) {
    $side = if ($Full) { 5000 } else { 512 }
    $repeats = if ($Full) { 5 } else { 3 }
    $checks = (New-Item -ItemType Directory -Force (Join-Path $build "results-$Backend")).FullName
    $suffix = if ($Variant -ne 'all') { "-$Variant" }
    $csv = Join-Path $build "loops-$Backend$suffix.csv"
    @(
        'variant,backend,rows,cols,workers,seconds'
        foreach ($variant in $Variants) {
            $reference = Join-Path $checks "$variant-seq.txt"
            Invoke-Program loops @($variant, 'seq', 77, 83, 1, $reference) | Out-Null
            $hash = (Get-FileHash -LiteralPath $reference).Hash
            Invoke-Program loops @($variant, 'seq', $side, $side, $repeats)
            foreach ($workers in (Get-WorkerCounts $Limit)) {
                $output = Join-Path $checks "$variant-$Backend-$workers.txt"
                if ($Backend -eq 'omp') {
                    $env:OMP_NUM_THREADS = $workers
                    $check = Invoke-Program loops @($variant, 'omp', 77, 83, 1, $output)
                } else {
                    $check = Invoke-Program loops_mpi @($variant, 77, 83, 1, $output) -Ranks $workers
                }
                if ($check.Split(',')[4] -ne "$workers" -or (Get-FileHash -LiteralPath $output).Hash -ne $hash) {
                    throw "Verification failed for $variant ($Backend, $workers workers)."
                }
                if ($Backend -eq 'omp') {
                    Invoke-Program loops @($variant, 'omp', $side, $side, $repeats)
                } else {
                    Invoke-Program loops_mpi @($variant, $side, $side, $repeats) -Ranks $workers
                }
            }
        }
    ) | Set-Content -LiteralPath $csv -Encoding Ascii
    Write-Host "Verified: $csv"
}

$oldThreads = $env:OMP_NUM_THREADS
$oldDynamic = $env:OMP_DYNAMIC
$oldWait = $env:OMP_WAIT_POLICY
$oldEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $env:OMP_NUM_THREADS = $Threads
    $env:OMP_DYNAMIC = 'FALSE'
    $env:OMP_WAIT_POLICY = 'PASSIVE'

    foreach ($name in $selected) {
        Write-Host "=== $($folders[$name]) ==="
        foreach ($source in (Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot $folders[$name]) -Filter '*.c' -File)) {
            if ($name -eq 'openmp' -and $IntroProgram -ne 'all' -and $source.BaseName -ne $IntroProgram) { continue }
            if ($source.BaseName -eq 'loops_mpi' -and !$needsLoopMpi) { continue }
            $flags = @('-lm')
            if ($source.BaseName -in $mpiPrograms) {
                $flags += @('-I', $mpiInclude, $mpiLibrary)
            } elseif ($name -eq 'pthreads') {
                $flags += '-pthread'
            } elseif ($name -in 'openmp', 'lab1', 'lab2', 'lab3') {
                $flags += '-fopenmp'
            }
            $program = $source.BaseName
            if ($source.BaseName -eq 'matmul') {
                $program = $matrixProgram
                if ($Cuda) { $flags += $cudaFlags }
            }
            $exe = Join-Path $build "$program.exe"
            & $gcc -O2 -std=c11 -Wall -Wextra -Wpedantic $source.FullName -o $exe @flags
            if ($LASTEXITCODE -ne 0) { throw "Could not compile $($source.Name)." }
        }
        if ($BuildOnly) { continue }

        switch ($name) {
            'mpi' {
                Invoke-Program mpi_hello -Ranks $Processes
                Invoke-Program mpi_harmonic @(10000000) -Ranks $Processes
                Invoke-Program mpi_ring -Ranks ([Math]::Max(2, $Processes))
            }
            'pthreads' {
                Invoke-Program pthread_hello
                Invoke-Program pthread_harmonic @(10000000)
                Invoke-Program pthread_sequential
            }
            'transport' {
                foreach ($scheme in 1..5) { Invoke-Program transport_seq @($scheme, 1000, 2000) }
                Invoke-Program transport_mpi @(1000, 2000) -Ranks $Processes
                Invoke-Program mpi_latency -Ranks 2
            }
            'integral' { Invoke-Program integralMPI @('1e-8') -Ranks $Processes }
            'openmp' {
                if ($IntroProgram -in 'all', 'omp_hello') { Invoke-Program omp_hello }
                if ($IntroProgram -in 'all', 'omp_harmonic') { Invoke-Program omp_harmonic @($N) }
                if ($IntroProgram -in 'all', 'omp_sequential') { Invoke-Program omp_sequential }
            }
            'lab1' {
                $sizes = if ($Full) { 32, 64, 128, 256, 512, 1024 } else { 32, 64, 128, 256 }
                $csv = Join-Path $build $(if ($Cuda) { 'matmul-cuda.csv' } else { 'matmul.csv' })
                Invoke-Program $matrixProgram @(512, 1, 1, 64, 'ones') | Out-Null
                @(
                    'n,method,threads,seconds'
                    foreach ($size in $sizes) { Invoke-Program $matrixProgram @($size, 3, $Threads, 64) }
                ) | Set-Content -LiteralPath $csv -Encoding Ascii
                Write-Host "Verified: $csv"
            }
            'lab2' {
                $ompVariants = @('ref', '2zh') | Where-Object { $Variant -in 'all', $_ }
                $mpiVariants = @('ref', '1zh', '3zh') | Where-Object { $Variant -in 'all', $_ }
                if ($ompVariants) { Invoke-LoopBenchmarks omp $ompVariants $Threads }
                if ($mpiVariants) { Invoke-LoopBenchmarks mpi $mpiVariants $Processes }
            }
            'lab3' {
                $csv = Join-Path $build 'numerov.csv'
                @(
                    'a,threads,points_per_thread,points,h,h_sqrt_a,iterations,y_center,residual,seconds'
                    foreach ($a in 100, 1000, 10000, 100000, 1000000) {
                        $minimum = [Math]::Floor(200 * [Math]::Sqrt($a)) + 2
                        $workers = [int][Math]::Max([Math]::Max(2, $Threads), [Math]::Ceiling($minimum / 4000))
                        $points = [int][Math]::Max(400, [Math]::Ceiling($minimum / $workers))
                        $solution = Join-Path $build "numerov-$a.csv"
                        Invoke-Program numerov @($a, $points, $workers, $solution)
                    }
                ) | Set-Content -LiteralPath $csv -Encoding Ascii
                Write-Host "Saved: $csv"
            }
        }
    }
} finally {
    $env:OMP_NUM_THREADS = $oldThreads
    $env:OMP_DYNAMIC = $oldDynamic
    $env:OMP_WAIT_POLICY = $oldWait
    [Console]::OutputEncoding = $oldEncoding
}
