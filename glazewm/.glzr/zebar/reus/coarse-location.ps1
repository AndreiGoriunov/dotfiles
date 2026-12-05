# Prints the approximate location from Windows Location Services as JSON for the Zebar weather provider.
# Coordinates are rounded to 1 decimal place (about 11 km), so the weather API never receives a precise position.
# Exits with code 1 when location is off or unavailable; the widget then falls back to IP-based location.

$ErrorActionPreference = 'Stop'

try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null = [Windows.Devices.Geolocation.Geolocator, Windows.Devices.Geolocation, ContentType = WindowsRuntime]

    $asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and
        $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    } | Select-Object -First 1

    $locator = [Windows.Devices.Geolocation.Geolocator]::new()
    # Default accuracy asks for a coarse fix; Windows still picks the source (Wi-Fi, IP, or GPS if present).
    $locator.DesiredAccuracy = [Windows.Devices.Geolocation.PositionAccuracy]::Default

    # Accepts a cached position up to 1 hour old and waits at most 10 seconds for a new one.
    $operation = $locator.GetGeopositionAsync([TimeSpan]::FromHours(1), [TimeSpan]::FromSeconds(10))
    $task = $asTask.MakeGenericMethod([Windows.Devices.Geolocation.Geoposition]).Invoke($null, @($operation))
    $position = $task.GetAwaiter().GetResult().Coordinate.Point.Position

    [ordered]@{
        latitude  = [math]::Round($position.Latitude, 1)
        longitude = [math]::Round($position.Longitude, 1)
    } | ConvertTo-Json -Compress
}
catch {
    [Console]::Error.WriteLine($_.Exception.GetBaseException().Message)
    exit 1
}
