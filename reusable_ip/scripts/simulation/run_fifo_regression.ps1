param(
    [Parameter(Mandatory=$true)]
    [string]$VivadoBin,

    [ValidateSet("sync","async","all")]
    [string]$Test = "all"
)

$ErrorActionPreference = "Stop"
$Root = (Resolve-Path "$PSScriptRoot\..\..").Path

$Cases = @(
    @{
        Type = "sync"
        Top = "sync_fifo_tb"
        RTL = "sync_fifo.sv"
        CheckKey = "CHECKS"
        ErrorKey = "ERRORS"
        Expected = 103185
    },
    @{
        Type = "async"
        Top = "async_fifo_tb"
        RTL = "async_fifo.sv"
        CheckKey = "TOTAL_CHECKS"
        ErrorKey = "TOTAL_ERRORS"
        Expected = 123039
    }
)

foreach ($Tool in @("xvlog","xelab","xsim")) {
    if (!(Test-Path "$VivadoBin\$Tool.bat")) {
        throw "Missing simulation tool: $Tool"
    }
}

$Passed = 0
$Total = 0

Push-Location "$Root\reports"

try {
    foreach ($Case in $Cases) {

        if ($Test -ne "all" -and $Test -ne $Case.Type) {
            continue
        }

        $Top = $Case.Top
        $RTL = "$Root\rtl\fifo\$($Case.RTL)"
        $TB = "$Root\verification\tb\$Top.sv"
        $Snapshot = "${Top}_portable"
        $Log = "${Top}_portable.log"

        Write-Output "REGRESSION_BEGIN=$Top"

        foreach ($File in @($RTL,$TB)) {
            if (!(Test-Path $File)) {
                throw "Missing source: $File"
            }
        }

        & "$VivadoBin\xvlog.bat" -sv $RTL $TB

        if ($LASTEXITCODE -ne 0) {
            throw "Compilation failed: $Top"
        }

        & "$VivadoBin\xelab.bat" "work.$Top" -s $Snapshot

        if ($LASTEXITCODE -ne 0) {
            throw "Elaboration failed: $Top"
        }

        if (Test-Path $Log) {
            Remove-Item $Log -Force
        }

        & "$VivadoBin\xsim.bat" $Snapshot -runall -log $Log

        if ($LASTEXITCODE -ne 0) {
            throw "Simulation failed: $Top"
        }

        $Text = Get-Content $Log -Raw

        $C = [regex]::Match(
            $Text,
            "(?m)^\s*$($Case.CheckKey)=(\d+)\s*$"
        )

        $E = [regex]::Match(
            $Text,
            "(?m)^\s*$($Case.ErrorKey)=(\d+)\s*$"
        )

        if (!$C.Success -or !$E.Success) {
            throw "Regression counters missing: $Top"
        }

        $Checks = [long]$C.Groups[1].Value
        $Errors = [long]$E.Groups[1].Value

        if ($Errors -ne 0 -or $Checks -ne $Case.Expected) {
            throw "Regression mismatch: $Top"
        }

        if ($Text -match '(?im)^\s*(ERROR:|FATAL:|Fatal:)') {
            throw "Simulator error detected: $Top"
        }

        $Total += $Checks
        $Passed++

        Write-Output "REGRESSION_CHECKS=$Top/$Checks"
        Write-Output "REGRESSION_ERRORS=$Top/$Errors"
        Write-Output "REGRESSION_PASS=$Top"
    }
}
finally {
    Pop-Location
}

$ExpectedTests = if ($Test -eq "all") { 2 } else { 1 }

if ($Passed -ne $ExpectedTests) {
    throw "Incomplete regression"
}

Write-Output "PORTABLE_REGRESSIONS_PASSED=$Passed"
Write-Output "PORTABLE_TOTAL_CHECKS=$Total"
Write-Output "PORTABLE_SIMULATION=PASS"
