# 20-second header-only capture (pktmon). Needs Administrator; re-launches itself elevated.
$out = Join-Path $PSScriptRoot 'cap'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator')) {
  Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
  return
}
New-Item -ItemType Directory -Force $out | Out-Null
Set-Location $out
function Tcp { $s = netstat -s -p tcp; @([long](($s | Select-String 'Segments Sent').ToString().Split('=')[1]), [long](($s | Select-String 'Segments Retransmitted').ToString().Split('=')[1])) }
function Drops { (Get-NetAdapterStatistics | Measure-Object -Property ReceivedDiscardedPackets, OutboundDiscardedPackets -Sum | Measure-Object -Property Sum -Sum).Sum }
$t0 = Tcp; $d0 = Drops
pktmon stop 2>$null | Out-Null
pktmon filter remove
pktmon start --capture --comp nics --pkt-size 96 -f cap.etl | Out-Null
Write-Host 'Capturing 20 seconds (headers only, first 96 bytes of each packet)...'
Start-Sleep -Seconds 20
pktmon stop | Out-Null
$t1 = Tcp; $d1 = Drops
$sent = $t1[0] - $t0[0]; $rtx = $t1[1] - $t0[1]
$rtxPct = [math]::Round(100 * $rtx / [math]::Max(1, $sent), 2)
$dns = 1..5 | ForEach-Object { (Measure-Command { Resolve-DnsName www.google.com -DnsOnly -NoHostsFile -ErrorAction SilentlyContinue }).TotalMilliseconds }
$dnsMax = [math]::Round(($dns | Measure-Object -Maximum).Maximum)
$summary = "NETTEST rtx=$rtxPct drops=$($d1 - $d0) dnsmax=$dnsMax sent=$sent"
$na = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Virtual' } | Select-Object -First 1
if ($na) { $summary += " link=$([math]::Round($na.ReceiveLinkSpeed / 1e6)) linktype=$(if ($na.PhysicalMediaType -match '802.11') {'wifi'} else {'wired'})" }
$summary | Out-File summary.txt
Write-Host $summary -ForegroundColor Green
pktmon etl2txt cap.etl -o cap.txt | Out-Null
pktmon etl2pcap cap.etl -o cap.pcapng 2>$null | Out-Null
pktmon counters 2>$null | Out-File counters.txt
Get-ChildItem | Select-Object Name, Length
Write-Host 'Done. You can close this window.'
Start-Sleep -Seconds 5
