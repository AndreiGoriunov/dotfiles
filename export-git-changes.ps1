#requires -Version 7.0

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Invoke-Git {
  param([Parameter(Mandatory)][string[]] $Arguments)

  $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
  $startInfo.FileName = "git"
  $startInfo.WorkingDirectory = (Get-Location).Path
  $startInfo.UseShellExecute = $false
  $startInfo.RedirectStandardOutput = $true
  $startInfo.RedirectStandardError = $true
  $startInfo.StandardOutputEncoding = [System.Text.Encoding]::UTF8
  foreach ($argument in $Arguments) {
    $startInfo.ArgumentList.Add($argument)
  }

  $process = [System.Diagnostics.Process]::new()
  $process.StartInfo = $startInfo
  try {
    [void]$process.Start()
    $errorTask = $process.StandardError.ReadToEndAsync()
    $output = $process.StandardOutput.ReadToEnd()
    $process.WaitForExit()
    $errorOutput = $errorTask.GetAwaiter().GetResult()
    if ($process.ExitCode -ne 0) {
      throw "git $($Arguments -join ' ') failed: $errorOutput"
    }
    return $output
  } finally {
    $process.Dispose()
  }
}

$repoRoot = (Invoke-Git @("rev-parse", "--show-toplevel")).TrimEnd("`r", "`n")
$outputDirectory = Join-Path $repoRoot "output"
$changedFiles = (
  (Invoke-Git @("-C", $repoRoot, "ls-files", "--modified", "--others", "--exclude-standard", "-z")) +
  (Invoke-Git @("-C", $repoRoot, "diff", "--cached", "--name-only", "--diff-filter=ACMRT", "-z"))
).Split([char]0, [System.StringSplitOptions]::RemoveEmptyEntries) | Sort-Object -Unique

$copies = [System.Collections.Generic.List[object]]::new()
$destinations = @{}
foreach ($relativePath in $changedFiles) {
  if ($relativePath -match "^(input|output)/") {
    continue
  }

  $source = Join-Path $repoRoot $relativePath
  if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    Write-Warning "Skipping deleted file or non-file entry: $relativePath"
    continue
  }

  $parts = $relativePath.Split('/')
  $name = $parts[-1]
  if ($parts.Count -gt 1) {
    $name += "." + ($parts[0..($parts.Count - 2)] -join ".")
  }
  $name += ".txt"

  if ($destinations.ContainsKey($name)) {
    throw "Output filename collision: '$relativePath' and '$($destinations[$name])' both map to '$name'."
  }
  $destinations[$name] = $relativePath
  $copies.Add([pscustomobject]@{
    Source = $source
    Destination = Join-Path $outputDirectory $name
    Name = $name
    RelativePath = $relativePath
  })
}

New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
foreach ($copy in $copies) {
  Copy-Item -LiteralPath $copy.Source -Destination $copy.Destination -Force
}
$manifest = [System.Text.StringBuilder]::new()
foreach ($copy in $copies) {
  [void]$manifest.Append($copy.Name).Append([char]0).Append($copy.RelativePath).Append([char]0)
}
[System.IO.File]::WriteAllText(
  (Join-Path $outputDirectory "paths.nul"),
  $manifest.ToString(),
  [System.Text.UTF8Encoding]::new($false)
)
Write-Host "Copied $($copies.Count) file(s) to $outputDirectory"
