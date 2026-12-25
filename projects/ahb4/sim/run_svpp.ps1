param(
    [string]$TestName = "ahb_full_test",
    [int]$Seed = 42,
    [string]$VcdPath = "sim/ahb4_tb.vcd",
    [string]$FstPath = "sim/ahb4_tb.fst",
    [string]$LogPath = "sim/ahb4_sim.log"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $RepoRoot

try {
    Write-Host "[run_svpp] Simulating $TestName (seed=$Seed) with SV++..." -ForegroundColor Cyan
    & svpp -f sim/filelist_svpp.f --top tb_top "+UVM_TESTNAME=$TestName" --seed $Seed --vcd $VcdPath --fst $FstPath --max-time 10000000 | Tee-Object -FilePath $LogPath
    $ExitCode = $LASTEXITCODE
    if ($ExitCode -ne 0) {
        Write-Host "[run_svpp] Simulation FAILED with exit code $ExitCode" -ForegroundColor Red
        exit $ExitCode
    }

    Write-Host "`n[run_svpp] Collecting stats & SVA assertion summary..." -ForegroundColor Cyan
    & svpp -f sim/filelist_svpp.f --top tb_top "+UVM_TESTNAME=$TestName" --seed $Seed --max-time 10000000 --stats-json | Tee-Object -FilePath "sim/ahb4_stats.json"
    Write-Host "`n[run_svpp] Waveforms written to $VcdPath and $FstPath" -ForegroundColor Green
} finally {
    Pop-Location
}
