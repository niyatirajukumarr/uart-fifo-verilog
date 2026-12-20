# Windows equivalent of `make` (Icarus Verilog + GTKWave), no make needed.
#   .\sim\run_tests.ps1                 run all three testbenches
#   .\sim\run_tests.ps1 tb_uart_top     run one
#   .\sim\run_tests.ps1 tb_uart_tx -Wave   run one and open the VCD in GTKWave
param(
    [string]$Tb = "all",
    [switch]$Wave
)
$ErrorActionPreference = "Stop"
$root  = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root "build"
New-Item -ItemType Directory -Force $build | Out-Null
$rtl = Get-ChildItem (Join-Path $root "rtl") -Filter *.v | ForEach-Object { $_.FullName }
$tbs = if ($Tb -eq "all") { @("tb_sync_fifo", "tb_uart_tx", "tb_uart_top") } else { @($Tb) }

$failed = 0
Push-Location $build
try {
    foreach ($t in $tbs) {
        Write-Host "##### $t" -ForegroundColor Cyan
        & iverilog -g2005 -Wall -DDUMP_VCD -o "$t.vvp" @rtl (Join-Path $root "tb\$t.v")
        if ($LASTEXITCODE -ne 0) { $failed++; continue }
        $out = & vvp -n "$t.vvp" | Where-Object { $_ -notmatch "VCD info" }
        $out | ForEach-Object { Write-Host $_ }
        if ($out -match "FAIL") { $failed++ }
        if ($Wave) { Start-Process gtkwave "$t.vcd" }
    }
} finally { Pop-Location }

if ($failed -eq 0) { Write-Host "`nAll testbenches passed." -ForegroundColor Green }
else { Write-Host "`n$failed testbench(es) failed." -ForegroundColor Red; exit 1 }
