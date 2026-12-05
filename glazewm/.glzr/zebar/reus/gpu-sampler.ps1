# Streams GPU load and memory for the Zebar GPU widget as one compact JSON array per line, every 4 seconds.
# Reads Windows performance counters, so it works for any vendor and does not wake a sleeping discrete GPU.
# Exits after 300 samples (20 minutes) so an orphaned process can't run forever; the widget restarts it on exit code 0.

$adapters = @{}
foreach ($key in Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\DirectX' -ErrorAction SilentlyContinue) {
    $info = Get-ItemProperty -LiteralPath $key.PSPath
    if (-not $info.Description -or $null -eq $info.AdapterLuid) { continue }
    $luid = [int64]$info.AdapterLuid
    $id = 'luid_0x{0:x8}_0x{1:x8}' -f ($luid -shr 32), ($luid -band 4294967295)
    $adapters[$id] = @{
        name           = ($info.Description -replace '\((R|TM)\)', '').Trim()
        dedicatedTotal = [int64]$info.DedicatedVideoMemory
        sharedTotal    = [int64]$info.SharedSystemMemory
    }
}

# Only 3D engines: enumerating every engine instance costs roughly 5 times more CPU per sample.
$paths = @(
    '\GPU Engine(*engtype_3D)\Utilization Percentage',
    '\GPU Adapter Memory(*)\Dedicated Usage',
    '\GPU Adapter Memory(*)\Shared Usage'
)
$count = 0

# Processes exiting between samples raise transient counter errors, so ignore them and detect total failure below.
Get-Counter -Counter $paths -SampleInterval 4 -MaxSamples 300 -ErrorAction SilentlyContinue | ForEach-Object {
    $count++
    $gpus = @{}
    $engines = @{}

    foreach ($sample in $_.CounterSamples) {
        if ($sample.InstanceName -notmatch '(luid_0x[0-9a-f]{8}_0x[0-9a-f]{8})_phys_(\d+)(?:_eng_(\d+))?') { continue }
        $id = $Matches[1].ToLowerInvariant()
        # Hide software adapters such as the Microsoft Basic Render Driver.
        $adapter = $adapters[$id]
        if (-not $adapter -or $adapter.name -eq 'Microsoft Basic Render Driver') { continue }

        if (-not $gpus.ContainsKey($id)) {
            $gpus[$id] = [ordered]@{
                name           = $adapter.name
                load           = 0
                dedicated      = 0
                dedicatedTotal = $adapter.dedicatedTotal
                shared         = 0
                sharedTotal    = $adapter.sharedTotal
            }
        }

        $counter = $sample.Path.Substring($sample.Path.LastIndexOf('\') + 1)
        if ($counter -eq 'utilization percentage') {
            # Sum per-process usage of each engine, like Task Manager.
            $engine = "$id`_$($Matches[2])_$($Matches[3])"
            $engines[$engine] = [double]$engines[$engine] + $sample.CookedValue
            $gpus[$id].load = [math]::Max($gpus[$id].load, [math]::Min(100, [math]::Round($engines[$engine])))
        }
        elseif ($counter -eq 'dedicated usage') { $gpus[$id].dedicated += [int64]$sample.CookedValue }
        elseif ($counter -eq 'shared usage') { $gpus[$id].shared += [int64]$sample.CookedValue }
    }

    ConvertTo-Json -Compress -InputObject @($gpus.Values | Sort-Object { $_.name })
}

if ($count -eq 0) {
    [Console]::Error.WriteLine('GPU performance counters are unavailable.')
    exit 1
}
