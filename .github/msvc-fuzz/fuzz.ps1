# Run 'mobical --do-not-fork <seed>' for random seeds, one process per seed,
# until the time is up or every worker has done 'MaxRuns' runs.
param(
  [Parameter(Mandatory)] [string] $Exe,
  [Parameter(Mandatory)] [string] $Out,
  [double] $Minutes = 1,
  [int] $Workers = 4,
  [int] $MaxRuns = 0,
  [int] $TimeoutSeconds = 120
)

$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$deadline = (Get-Date).AddMinutes($Minutes)

$results = 1..$Workers | ForEach-Object -ThrottleLimit $Workers -Parallel {
  $exe = $using:Exe; $out = $using:Out; $deadline = $using:deadline
  $maxRuns = $using:MaxRuns; $timeout = $using:TimeoutSeconds
  $rng = [System.Random]::new()
  $runs = 0; $fails = @(); $timeouts = @()
  while ((Get-Date) -lt $deadline -and ($maxRuns -eq 0 -or $runs -lt $maxRuns)) {
    $seed = [uint64] $rng.NextInt64()
    $log = Join-Path $out "$seed"
    # 'cmd' owns the log files, so they are closed when it exits.
    $info = [System.Diagnostics.ProcessStartInfo]::new('cmd.exe')
    $info.Arguments = "/d /c `"`"$exe`" --do-not-fork $seed > `"$log.out`" 2> `"$log.err`"`""
    $info.UseShellExecute = $false
    $p = [System.Diagnostics.Process]::Start($info)
    if (-not $p.WaitForExit($timeout * 1000)) {
      $p.Kill($true); $p.WaitForExit(); $timeouts += $seed
    } elseif ($p.ExitCode -ne 0) {
      $fails += "$seed (exit $($p.ExitCode))"
    } else {
      Remove-Item "$log.out", "$log.err" -ErrorAction SilentlyContinue
    }
    $runs++
  }
  [pscustomobject] @{ Worker = $_; Runs = $runs; Fails = $fails; Timeouts = $timeouts }
}

$runs = ($results | Measure-Object Runs -Sum).Sum
$fails = @($results | ForEach-Object { $_.Fails })
$timeouts = @($results | ForEach-Object { $_.Timeouts })
$summary = @(
  "runs: $runs"
  "failures: $($fails.Count)"
  $fails | ForEach-Object { "  $_" }
  "timeouts after $TimeoutSeconds s: $($timeouts.Count)"
  $timeouts | ForEach-Object { "  $_" }
)
$summary | Set-Content (Join-Path $Out 'summary.txt')
$summary | Write-Host

# Write the trace of every failing seed, so that it can be replayed elsewhere.
foreach ($seed in @($fails | ForEach-Object { ($_ -split ' ')[0] }) + $timeouts) {
  & $Exe --do-not-execute "$seed" (Join-Path $Out "$seed.trace") *> $null
}

[pscustomobject] @{ Runs = $runs; Fails = $fails.Count; Timeouts = $timeouts.Count }
