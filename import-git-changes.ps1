#requires -Version 7.0

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Assert-NoLink {
  param([Parameter(Mandatory)][string] $Path)

  try {
    $item = Get-Item -LiteralPath $Path -Force
  } catch [System.Management.Automation.ItemNotFoundException] {
    return
  }
  if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw "Refusing to import through a link: $Path"
  }
}

$rootOutput = & git rev-parse --show-toplevel
if ($LASTEXITCODE -ne 0) {
  throw "Run this script inside a Git repository."
}
$repoRoot = [System.IO.Path]::GetFullPath($rootOutput)
$inputDirectory = Join-Path $repoRoot "input"
Assert-NoLink $inputDirectory
if (-not (Test-Path -LiteralPath $inputDirectory -PathType Container)) {
  throw "Input directory does not exist: $inputDirectory"
}
$manifestPath = Join-Path $inputDirectory "paths.nul"
Assert-NoLink $manifestPath
$manifest = [System.Text.UTF8Encoding]::new($false, $true).GetString(
  [System.IO.File]::ReadAllBytes($manifestPath)
)
$fields = $manifest.Split([char]0)
if ($fields[-1] -ne "" -or $fields.Count % 2 -ne 1) {
  throw "Invalid paths.nul: expected NUL-terminated filename/path pairs."
}

$paths = @{}
$destinations = @{}
for ($i = 0; $i -lt $fields.Count - 1; $i += 2) {
  $name = $fields[$i]
  $relativePath = $fields[$i + 1]
  $parts = $relativePath.Split('/')
  if ($name -notlike "*.txt" -or $name.Contains('/') -or $name.Contains('\') -or
      $name.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0 -or
      $relativePath.Contains('\') -or $parts[0] -match "^(\.git|input|output)$") {
    throw "Unsafe manifest entry: '$name' => '$relativePath'."
  }
  foreach ($part in $parts) {
    if ($part -in @("", ".", "..") -or
        $part.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0 -or
        $part.EndsWith(".") -or $part.EndsWith(" ") -or
        ($IsWindows -and $part -match "^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)")) {
      throw "Unsafe destination path: $relativePath"
    }
  }
  if ($paths.ContainsKey($name) -or $destinations.ContainsKey($relativePath)) {
    throw "Duplicate manifest filename or destination: '$name' => '$relativePath'."
  }
  foreach ($existingPath in $destinations.Keys) {
    if ($relativePath.StartsWith("$existingPath/", [System.StringComparison]::OrdinalIgnoreCase) -or
        $existingPath.StartsWith("$relativePath/", [System.StringComparison]::OrdinalIgnoreCase)) {
      throw "Conflicting file and directory destinations: '$existingPath' and '$relativePath'."
    }
  }
  $paths[$name] = $relativePath
  $destinations[$relativePath] = $name
}

$copies = [System.Collections.Generic.List[object]]::new()
foreach ($file in Get-ChildItem -LiteralPath $inputDirectory -Force) {
  if ($file.Name -eq "paths.nul") {
    continue
  }
  Assert-NoLink $file.FullName
  if ($file.PSIsContainer) {
    continue
  }
  if (-not $paths.ContainsKey($file.Name)) {
    throw "No manifest mapping for input file: $($file.Name)"
  }
  $destination = $repoRoot
  $parts = $paths[$file.Name].Split('/')
  for ($i = 0; $i -lt $parts.Count; $i++) {
    $destination = Join-Path $destination $parts[$i]
    Assert-NoLink $destination
    if (Test-Path -LiteralPath $destination) {
      $isDirectory = Test-Path -LiteralPath $destination -PathType Container
      if (($i -lt $parts.Count - 1) -ne $isDirectory) {
        throw "Destination has the wrong file type: $destination"
      }
    }
  }
  $copies.Add([pscustomobject]@{
    Source = $file.FullName
    Destination = $destination
  })
}

foreach ($copy in $copies) {
  New-Item -ItemType Directory -Path (Split-Path -Parent $copy.Destination) -Force | Out-Null
  Copy-Item -LiteralPath $copy.Source -Destination $copy.Destination -Force
}
Write-Host "Imported $($copies.Count) file(s) from $inputDirectory"
