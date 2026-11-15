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

function Get-CompanionProcesses($Companion) {
  $imageName = Split-Path -Leaf $Companion.Path
  Get-CimInstance Win32_Process -Filter "Name = '$imageName'" |
    Where-Object {
      [string]::Equals($_.ExecutablePath, $Companion.Path, [StringComparison]::OrdinalIgnoreCase)
    }
}

function Stop-Companion($Companion) {
  $processIds = @(Get-CompanionProcesses $Companion | ForEach-Object ProcessId)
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