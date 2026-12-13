param(
    [string]$Vivado = "C:\2025.1\Vivado",

    [string]$ProjectRoot = "",

    [string]$RtlRoot = "",

    [ValidateSet("U06","U07","U09_SYNC","U09_ASYNC","ALL")]
    [string]$Suite = "ALL"
)

$ErrorActionPreference = "Stop"

if (!$ProjectRoot) {

    $ProjectRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
}

if (!$RtlRoot) {
    $RtlRoot = $ProjectRoot
}

$ProjectRoot = (Resolve-Path $ProjectRoot).Path
$RtlRoot = (Resolve-Path $RtlRoot).Path

$uvm = Join-Path $ProjectRoot "uvm"

if (!(Test-Path "$Vivado\settings64.bat")) {
    throw "Vivado settings64.bat not found."
}

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"

$out = Join-Path $ProjectRoot "uvm_runs\$stamp"

New-Item -ItemType Directory -Path $out -Force | Out-Null

function Find-Rtl {

    param(
        [string]$Name,
        [string]$ExpectedHash
    )

    $matches = @(
        Get-ChildItem $RtlRoot -Recurse -File -Filter $Name |
        Where-Object {
            $_.FullName -notmatch '\\evidence\\|\\uvm_runs\\|\\\.git\\'
        }
    )

    if ($matches.Count -eq 0) {
        throw "RTL source not found: $Name"
    }

    $qualified = @(
        $matches |
        Where-Object {
            (Get-FileHash -LiteralPath $_.FullName).Hash -eq $ExpectedHash
        }
    )

    if ($qualified.Count -eq 0) {
        throw "Qualified RTL hash not found: $Name"
    }

    return $qualified[0].FullName
}

$common = @(
    "$uvm\foundation\fifo_uvm_cfg_pkg.sv"
    "$uvm\foundation\fifo_write_if.sv"
    "$uvm\foundation\fifo_read_if.sv"
    "$uvm\foundation\fifo_sync_status_if.sv"
    "$uvm\foundation\fifo_reset_if.sv"
    "$uvm\foundation\fifo_uvm_item_pkg.sv"
    "$uvm\stimulus\fifo_uvm_sequencer_pkg.sv"
    "$uvm\stimulus\fifo_uvm_sequence_pkg.sv"
    "$uvm\stimulus\fifo_uvm_driver_pkg.sv"
    "$uvm\checking\fifo_uvm_monitor_pkg.sv"
    "$uvm\checking\fifo_uvm_scoreboard_pkg.sv"
    "$uvm\environment\fifo_uvm_agent_pkg.sv"
    "$uvm\environment\fifo_uvm_env_pkg.sv"
    "$uvm\environment\fifo_uvm_virtual_sequence_pkg.sv"
    "$uvm\regression\fifo_uvm_fast_driver_pkg.sv"
)

$asyncPkg = "$uvm\async_regression\fifo_uvm_async_regression_pkg.sv"

$resetPkgs = @(
    "$uvm\reset_regression\fifo_uvm_reset_driver_pkg.sv"
    "$uvm\reset_regression\fifo_uvm_reset_scoreboard_pkg.sv"
)

$configs = @(
    @{Name="WRITE_FAST"; W=5; R=7}
    @{Name="READ_FAST"; W=7; R=5}
    @{Name="ASYMMETRIC"; W=3; R=11}
)

$rtlHashes = @{
    "reset_synchronizer.sv" = "C5A86A9EF3252F314A358DB56A7F81D1D835A29F5EE9FED5582F65282D96044F"
    "async_fifo.sv" = "A57D39B8FCC7F8AAAB9BCBE5BAA60BB6DC72695FE7FD0084D49B8D4E6777C1E9"
    "async_fifo_reset_safe.sv" = "CE7EFFB742CE8693FB2D4F8570FB4C78259A8283F52AE59253765B7068B97096"
    "sync_fifo.sv" = "12410B3B83D2D8D853F0B067319D782B26F0CF832ABD600988AA656CE3701B77"
}

$suites = if ($Suite -eq "ALL") {
    @("U06","U07","U09_SYNC","U09_ASYNC")
} else {
    @($Suite)
}

$runResults = @()

foreach ($name in $suites) {

    $build = Join-Path $out $name

    New-Item -ItemType Directory -Path $build -Force | Out-Null

    $sources = @($common)

    $isAsync = $name -in "U07","U09_ASYNC"

    if ($isAsync) {

        $sources += $asyncPkg

        foreach ($rtlName in @(
            "reset_synchronizer.sv"
            "async_fifo.sv"
            "async_fifo_reset_safe.sv"
        )) {

            $sources += (Find-Rtl $rtlName $rtlHashes[$rtlName])
        }

    } else {

        $sources += (Find-Rtl "sync_fifo.sv" $rtlHashes["sync_fifo.sv"])
    }

    switch ($name) {

        "U06" {

            $sources += @(
                "$uvm\regression\fifo_uvm_sync_regression_pkg.sv"
                "$uvm\regression\fifo_u06_tb.sv"
            )

            $top = "fifo_u06_tb"
            $seeds = @(101,202,303,404,505)
            $marker = "U06_SEED_RESULT=PASS"
        }

        "U07" {

            $sources += "$uvm\async_regression\fifo_u07_tb.sv"

            $top = "fifo_u07_tb"
            $seeds = @(101,202,303)
            $marker = "U07_SEED_RESULT=PASS"
        }

        "U09_SYNC" {

            $sources += $asyncPkg
            $sources += $resetPkgs

            $sources += @(
                "$uvm\reset_regression\fifo_uvm_sync_reset_test_pkg.sv"
                "$uvm\reset_regression\fifo_u09_sync_tb.sv"
            )

            $top = "fifo_u09_sync_tb"
            $seeds = @(101,202,303)
            $marker = "U09_SYNC_SEED_RESULT=PASS"
        }

        "U09_ASYNC" {

            $sources += $resetPkgs

            $sources += @(
                "$uvm\reset_regression\fifo_uvm_async_reset_test_pkg.sv"
                "$uvm\reset_regression\fifo_u09_async_tb.sv"
            )

            $top = "fifo_u09_async_tb"
            $seeds = @(101,202,303)
            $marker = "U09_ASYNC_SEED_RESULT=PASS"
        }
    }

    foreach ($file in $sources) {

        if (!(Test-Path -LiteralPath $file)) {
            throw "Missing source: $file"
        }
    }

    $sourceHashes = @(
        foreach ($file in $sources) {

            Get-FileHash -LiteralPath $file -Algorithm SHA256
        }
    )

    $sourceHashes | Export-Csv "$build\compile_source_hashes.csv" -NoTypeInformation

    $sourceArgs = (
        $sources | ForEach-Object { "`"$_`"" }
    ) -join " "

    $snapshot = "${top}_snapshot"

    $batch = "$build\build.cmd"

    @(
        "@echo off"
        "call `"$Vivado\settings64.bat`""
        "if errorlevel 1 exit /b 10"
        "cd /d `"$build`""
        "call `"$Vivado\bin\xvlog.bat`" -sv -L uvm $sourceArgs -log compile.log"
        "if errorlevel 1 exit /b 20"
        "call `"$Vivado\bin\xelab.bat`" -L uvm --timescale 1ns/1ps $top -s $snapshot -log elaboration.log"
        "exit /b %errorlevel%"
    ) | Set-Content $batch -Encoding ASCII

    & cmd.exe /d /c "`"$batch`""

    if ($LASTEXITCODE -ne 0) {
        throw "$name build failed."
    }

    $runConfigs = if ($isAsync) {
        $configs
    } else {
        @(@{Name="SYNC"; W=5; R=5})
    }

    foreach ($config in $runConfigs) {

        foreach ($seed in $seeds) {

            $runName = "$($config.Name)_$seed"

            $plus = if ($isAsync) {
                "-testplusarg `"WR_HALF=$($config.W)`" -testplusarg `"RD_HALF=$($config.R)`""
            } else {
                ""
            }

            $batch = "$build\run_$runName.cmd"

            @(
                "@echo off"
                "call `"$Vivado\settings64.bat`""
                "if errorlevel 1 exit /b 10"
                "cd /d `"$build`""
                "call `"$Vivado\bin\xsim.bat`" $snapshot -sv_seed $seed $plus -runall -log simulation_$runName.log"
                "exit /b %errorlevel%"
            ) | Set-Content $batch -Encoding ASCII

            & cmd.exe /d /c "`"$batch`""

            if ($LASTEXITCODE -ne 0) {
                throw "$name $runName simulation failed."
            }

            $log = Get-Content "$build\simulation_$runName.log" -Raw

            if (!$log.Contains($marker) -or
                $log -notmatch '(?m)UVM_ERROR\s*:\s*0\s*$' -or
                $log -notmatch '(?m)UVM_FATAL\s*:\s*0\s*$' -or
                $log -match '(?im)^\s*(ERROR|FATAL)\s*:') {

                throw "$name $runName qualification failed."
            }

            if ($isAsync) {

                $clockMarker = "U07_CLOCK_PERIODS_NS=$($config.W*2)/$($config.R*2)"

                if (!$log.Contains($clockMarker)) {
                    throw "Clock configuration verification failed."
                }
            }

            $runResults += [PSCustomObject]@{
                Suite = $name
                Configuration = $config.Name
                Seed = $seed
                UVMErrors = 0
                UVMFatals = 0
                Result = "PASS"
            }

            $runResults | Export-Csv "$out\regression_results.csv" -NoTypeInformation

            Write-Host "$name $runName PASS" -ForegroundColor Green
        }
    }

    foreach ($entry in $sourceHashes) {

        if ((Get-FileHash -LiteralPath $entry.Path).Hash -ne $entry.Hash) {
            throw "Source integrity changed: $($entry.Path)"
        }
    }
}

Write-Host "REQUESTED_REGRESSION_SUITES=PASS"
Write-Host "REGRESSION_RUNS_PASSED=$($runResults.Count)"
Write-Host "RESULTS_DIRECTORY=$out"
