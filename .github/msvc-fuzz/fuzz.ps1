# Run 'mobical --do-not-fork <size> <seed>' for random seeds, one process
# per seed, until the time is up or every worker has done 'MaxRuns' runs.
# Worker 'i' generates traces of size 'Sizes[i mod count]'.
param(
  [Parameter(Mandatory)] [string] $Exe,
  [Parameter(Mandatory)] [string] $Out,
  [double] $Minutes = 1,
  [int] $Workers = 4,
  [int] $MaxRuns = 0,
  [int] $TimeoutSeconds = 300,
  [string[]] $Sizes = @('default', 'default', '--medium', '--big')
)

$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$deadline = (Get-Date).AddMinutes($Minutes)

$results = 1..$Workers | ForEach-Object -ThrottleLimit $Workers -Parallel {
  $exe = $using:Exe; $out = $using:Out; $deadline = $using:deadline
  $maxRuns = $using:MaxRuns; $timeout = $using:TimeoutSeconds
  $sizes = $using:Sizes
  $size = $sizes[($_ - 1) % $sizes.Count]
  $flag = if ($size -eq 'default') { '' } else { $size }
  $rng = [System.Random]::new()
  $runs = 0; $fails = @(); $timeouts = @()
  $start = Get-Date
  while ((Get-Date) -lt $deadline -and ($maxRuns -eq 0 -or $runs -lt $maxRuns)) {
    $seed = [uint64] $rng.NextInt64()
    $log = Join-Path $out "$seed"
    # 'cmd' owns the log files, so they are closed when it exits.
    $info = [System.Diagnostics.ProcessStartInfo]::new('cmd.exe')
    $info.Arguments = "/d /c `"`"$exe`" --do-not-fork $flag $seed > `"$log.out`" 2> `"$log.err`"`""
    $info.UseShellExecute = $false
    $p = [System.Diagnostics.Process]::Start($info)
    if (-not $p.WaitForExit($timeout * 1000)) {
      $p.Kill($true); $p.WaitForExit(); $timeouts += "$seed $size"
    } elseif ($p.ExitCode -ne 0) {
      $fails += "$seed $size (exit $($p.ExitCode))"
    } else {
      Remove-Item "$log.out", "$log.err" -ErrorAction SilentlyContinue
    }
    $runs++
  }
  $seconds = ((Get-Date) - $start).TotalSeconds
  [pscustomobject] @{
    Worker = $_; Size = $size; Runs = $runs; Seconds = $seconds
    Fails = $fails; Timeouts = $timeouts
  }
}

$runs = ($results | Measure-Object Runs -Sum).Sum
$fails = @($results | ForEach-Object { $_.Fails })
$timeouts = @($results | ForEach-Object { $_.Timeouts })
$summary = @(
  $results | ForEach-Object {
    $ms = if ($_.Runs) { [math]::Round(1000 * $_.Seconds / $_.Runs) } else { 0 }
    "worker $($_.Worker) ($($_.Size)): $($_.Runs) runs, $ms ms per run, $($_.Fails.Count) failures"
  }
  "runs: $runs"
  "failures: $($fails.Count)"
  $fails | ForEach-Object { "  $_" }
  "timeouts after $TimeoutSeconds s: $($timeouts.Count)"
  $timeouts | ForEach-Object { "  $_" }
)
$summary | Set-Content (Join-Path $Out 'summary.txt')
$summary | Write-Host

# Write the trace of every failing seed, so that it can be replayed elsewhere.
$written = 0
foreach ($entry in @($fails) + @($timeouts)) {
  $seed, $size = ($entry -split ' ')[0, 1]
  $flag = if ($size -eq 'default') { @() } else { @($size) }
  $trace = Join-Path $Out "$seed.trace"
  & $Exe --do-not-execute @flag "$seed" $trace *> (Join-Path $Out "$seed.trace.log")
  if (Test-Path $trace) { $written++ }
}
"traces written: $written (last exit code $LASTEXITCODE)" | Tee-Object -Append (Join-Path $Out 'summary.txt') | Write-Host
# The exit code of the last trace write must not decide the step result.
$global:LASTEXITCODE = 0

[pscustomobject] @{ Runs = $runs; Fails = $fails.Count; Timeouts = $timeouts.Count }
