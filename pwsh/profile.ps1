Import-Module -Name Terminal-Icons

bat --completion ps1 | Out-String | Invoke-Expression

uv generate-shell-completion powershell | Out-String | Invoke-Expression

. 'C:\Users\SH319HA\AppData\Local\PowerShell\completions\mise.ps1'

# Parses `winget upgrade` text output (Microsoft.WinGet.Client COM server isn't registered on this machine)
function Get-WingetUpgrades {
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
    $lines = winget upgrade --accept-source-agreements 2>$null | ForEach-Object { ($_ -split "`r")[-1] }
    $hi = [Array]::FindIndex([string[]]$lines, [Predicate[string]]{ param($l) $l -match '^\s*Name\s+Id\s+Version' })
    if ($hi -lt 0) { return }
    $h = $lines[$hi]
    $idS = $h.IndexOf('Id'); $verS = $h.IndexOf('Version'); $avS = $h.IndexOf('Available'); $srcS = $h.IndexOf('Source')
    foreach ($l in $lines[($hi + 2)..($lines.Count - 1)]) {
        if ([string]::IsNullOrWhiteSpace($l) -or $l.Length -lt $avS -or $l -match '^\d+ upgrades? available') { break }
        $end = if ($srcS -gt 0 -and $l.Length -gt $srcS) { $srcS } else { $l.Length }
        [pscustomobject]@{
            Name      = $l.Substring(0, $idS).Trim()
            Id        = $l.Substring($idS, $verS - $idS).Trim()
            Version   = $l.Substring($verS, $avS - $verS).Trim()
            Available = $l.Substring($avS, $end - $avS).Trim()
        }
    }
}

# Display the 16 ANSI terminal colors with foreground and background samples.
function Show-Colors {
    $names = 'black', 'red', 'green', 'yellow', 'blue', 'purple', 'cyan', 'white'
    foreach ($i in 0..15) {
        $base = $names[$i % 8]
        $name = if ($i -lt 8) { $base } else { 'bright' + $base.Substring(0, 1).ToUpper() + $base.Substring(1) }
        $fg = if ($i -lt 8) { 30 + $i } else { 82 + $i }
        "`e[${fg}m{0,-14}`e[0m `e[$($fg + 10)m{1}`e[0m" -f $name, (' ' * 10)
    }
}

# Upgrade packages by their exact WinGet IDs.
function wup { param([Parameter(ValueFromRemainingArguments)][string[]]$Ids)
    foreach ($id in $Ids) { winget upgrade --id $id --exact }
}

# Pick available upgrades in a grid, then install the selected ones.
function wpick {
    Get-WingetUpgrades |
        Out-GridView -PassThru -Title 'Select upgrades (Ctrl+click)' |
        ForEach-Object { winget upgrade --id $_.Id --exact }
}