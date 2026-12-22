[CmdletBinding(SupportsShouldProcess)]
param(
  [ValidateSet('Start', 'Stop')]
  [string] $Action = 'Start'
)

$ErrorActionPreference = 'Stop'

# GlazeWM owns every process running from these executables.
function Get-Companions {
  @(
    [pscustomobject]@{
      Name = 'zebar'
      Path = (Get-Command zebar.exe).Source
      Environment = @{}
      # Temporary workaround for glzr-io/zebar#285 (fixed on master, not in 3.3.1):
      # killed zebar leaves child processes (WebView2, widget helper scripts such as
      # gpu-sampler.ps1) holding its inherited asset server socket on port 6124.
      # Remove once a release containing glzr-io/zebar#276 is installed.
      ChildCommandLine = '--webview-exe-name=zebar.exe'
      Port = 6124
    },
    [pscustomobject]@{
      Name = 'tacky-borders'
      Path = Join-Path $env:USERPROFILE 'apps\tacky-borders\tacky-borders.exe'
      Environment = @{
        TACKY_BORDERS_CONFIG_HOME = Join-Path $env:USERPROFILE '.glzr\tacky-borders'
      }
    }
  )
}

function Get-ProcessTree([int[]] $RootIds) {
  $all = @(Get-CimInstance Win32_Process)
  $found = [System.Collections.Generic.HashSet[int]]::new()
  $queue = [System.Collections.Generic.Queue[int]]::new($RootIds)
  while ($queue.Count) {
    $parentId = $queue.Dequeue()
    foreach ($process in $all | Where-Object { $_.ParentProcessId -eq $parentId }) {
      if ($found.Add([int] $process.ProcessId)) { $queue.Enqueue([int] $process.ProcessId) }
    }
  }
  $found
}

# Kills processes that outlive the companion and keep its port bound: its
# descendants (WebView2, widget helper scripts), plus orphans of a dead socket owner.
function Stop-CompanionChildren($Companion, [int[]] $Descendants = @()) {
  if (-not $Companion.Port) { return }

  $targets = [System.Collections.Generic.HashSet[int]]::new()
  foreach ($id in $Descendants) { [void] $targets.Add($id) }

  Get-CimInstance Win32_Process -Filter "Name = 'msedgewebview2.exe'" |
    Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Companion.ChildCommandLine) } |
    ForEach-Object { [void] $targets.Add([int] $_.ProcessId) }

  $owners = @(
    Get-NetTCPConnection -LocalPort $Companion.Port -State Listen -ErrorAction SilentlyContinue |
      ForEach-Object OwningProcess |
      Where-Object { -not (Get-Process -Id $_ -ErrorAction SilentlyContinue) }
  )
  if ($owners) {
    foreach ($id in Get-ProcessTree $owners) { [void] $targets.Add($id) }
  }

  $killed = $false
  foreach ($id in $targets) {
    if (-not (Get-Process -Id $id -ErrorAction SilentlyContinue)) { continue }
    if ($PSCmdlet.ShouldProcess("$($Companion.Name) child PID $id", 'Stop companion child')) {
      Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
      $killed = $true
    }
  }

  if ($killed -and -not $WhatIfPreference) {
    $deadline = (Get-Date).AddSeconds(10)
    while (
      (Get-NetTCPConnection -LocalPort $Companion.Port -State Listen -ErrorAction SilentlyContinue) -and
      (Get-Date) -lt $deadline
    ) {
      Start-Sleep -Milliseconds 200
    }
  }
}

function Get-CompanionProcesses($Companion) {
  $imageName = Split-Path -Leaf $Companion.Path
  Get-CimInstance Win32_Process -Filter "Name = '$imageName'" |
    Where-Object {
      [string]::Equals($_.ExecutablePath, $Companion.Path, [StringComparison]::OrdinalIgnoreCase)
    }
}

function Stop-Companion($Companion) {
  $processIds = @(Get-CompanionProcesses $Companion | ForEach-Object ProcessId)
  # Must be captured while the parent is alive; descendants are orphaned once it exits.
  $descendants = if ($Companion.Port -and $processIds) { @(Get-ProcessTree $processIds) } else { @() }
  foreach ($processId in $processIds) {
    if ($PSCmdlet.ShouldProcess("$($Companion.Name) PID $processId", 'Stop companion')) {
      try {
        Stop-Process -Id $processId -ErrorAction Stop
      } catch {
        if (Get-Process -Id $processId -ErrorAction SilentlyContinue) { throw }
      }
    }
  }

  if ($processIds -and -not $WhatIfPreference) {
    Wait-Process -Id $processIds -Timeout 5 -ErrorAction SilentlyContinue
  }

  Stop-CompanionChildren $Companion $descendants
}

function Start-Companion($Companion) {
  if (-not $PSCmdlet.ShouldProcess($Companion.Path, 'Start companion')) { return }

  $previous = @{}
  foreach ($name in $Companion.Environment.Keys) {
    $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    [Environment]::SetEnvironmentVariable($name, $Companion.Environment[$name], 'Process')
  }

  try {
    Start-Process -FilePath $Companion.Path -WorkingDirectory (Split-Path -Parent $Companion.Path) | Out-Null
  } finally {
    foreach ($name in $previous.Keys) {
      [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
    }
  }
}

foreach ($companion in Get-Companions) {
  try {
    Stop-Companion $companion
    if ($Action -eq 'Start') { Start-Companion $companion }
  } catch {
    Write-Warning "Failed to $($Action.ToLower()) $($companion.Name): $_"
  }
}