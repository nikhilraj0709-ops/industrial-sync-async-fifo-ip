param(
    [string]$Vivado = "",
    [string]$Part = "xc7s50csga324-1"
)

$ErrorActionPreference = "Stop"

$Root = (Resolve-Path "$PSScriptRoot\..\..").Path
$Script = Join-Path $PSScriptRoot "build_fifo.tcl"
$Output = Join-Path $Root "reports"

if (!$Vivado) {

    $Command = Get-Command vivado.bat `
        -ErrorAction SilentlyContinue

    if (!$Command) {
        $Command = Get-Command vivado `
            -ErrorAction SilentlyContinue
    }

    if ($Command) {
        $Vivado = $Command.Source
    }
}

if (!$Vivado -or !(Test-Path $Vivado)) {

    throw "Vivado not found. Supply -Vivado with the installation path."
}

$Log = Join-Path $Output "release_build.log"

Push-Location $Output

try {

    & $Vivado `
        -mode batch `
        -nojournal `
        -log $Log `
        -source $Script `
        -tclargs $Part $Output

    $RC = $LASTEXITCODE

} finally {

    Pop-Location
}

if (!(Test-Path $Log)) {
    throw "Build log missing"
}

$Lines = @(Get-Content $Log)

$Required = @(
    "RELEASE_BUILD_PASS=sync_fifo",
    "RELEASE_BUILD_PASS=async_fifo",
    "RELEASE_BUILD_PASS=async_fifo_reset_safe",
    "RELEASE_CDC_VALIDATION=PASS",
    "RELEASE_MODULES_BUILT=3",
    "STEP_23A_BUILD=PASS"
)

$Missing = @(
    $Required | Where-Object {
        $Lines -notcontains $_
    }
)

$Errors = @(
    $Lines | Where-Object {
        $_ -match '^ERROR:|^RELEASE_BUILD_ERROR='
    }
).Count

$Critical = @(
    $Lines | Where-Object {
        $_ -match '^CRITICAL WARNING:'
    }
).Count

if (
    $RC -ne 0 -or
    $Missing.Count -ne 0 -or
    $Errors -ne 0 -or
    $Critical -ne 0
) {

    $Missing

    throw "Portable release build failed. Review $Log"
}

Write-Host "PORTABLE_RELEASE_BUILD=PASS"
