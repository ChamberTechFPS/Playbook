#Requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Use only a local physical interface's configured IPv4 gateway.
$routes = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' |
    Where-Object { $_.NextHop -ne '0.0.0.0' } |
    Sort-Object { $_.RouteMetric + $_.InterfaceMetric })
$physical = @(Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Select-Object -ExpandProperty ifIndex)
$route = $routes | Where-Object { $physical -contains $_.InterfaceIndex } | Select-Object -First 1
if (!$route) { Write-Warning 'No physical IPv4 gateway available.'; exit 3 }
Write-Host "Testing $($route.InterfaceAlias) to its gateway. This does not measure game server latency."
$ping = New-Object Net.NetworkInformation.Ping
$times = @()
$changes = @()
$last = $null
try {
    foreach ($sample in 1..20) {
        try { $reply = $ping.Send([ipaddress]$route.NextHop, 750) }
        catch { $last = $null; continue }
        if ($reply.Status -eq 'Success') {
            $ms = $reply.RoundtripTime
            $times += $ms
            if ($null -ne $last) { $changes += [Math]::Abs($ms - $last) }
            $last = $ms
        } else { $last = $null }
        Start-Sleep -Milliseconds 250
    }
} finally { $ping.Dispose() }
if (!$times.Count) { Write-Warning 'No replies. The gateway may block ICMP. Result unknown.'; exit 3 }
$mean = ($times | Measure-Object -Average).Average
Write-Host ('Mean RTT {0:N1} ms, unanswered probes {1:P0}' -f $mean, (1 - $times.Count / 20))
if ($changes.Count) { Write-Host ('Mean consecutive RTT change {0:N1} ms' -f ($changes | Measure-Object -Average).Average) }
