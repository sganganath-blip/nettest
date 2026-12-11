# nettest DNS speed test - uses only Windows built-in Resolve-DnsName. No admin needed.
$sites = 'google.com','youtube.com','netflix.com','steampowered.com','wikipedia.org','amazon.com','microsoft.com','chatgpt.com'
$mine = @(Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses } | ForEach-Object { $_.ServerAddresses } | Select-Object -Unique)
$srv = [ordered]@{}
foreach ($m in $mine) { $srv["Yours $m"] = $m }
$srv['Cloudflare 1.1.1.1'] = '1.1.1.1'
$srv['Google 8.8.8.8'] = '8.8.8.8'
$srv['Quad9 9.9.9.9'] = '9.9.9.9'
$srv['Family: Cloudflare 1.1.1.3'] = '1.1.1.3'
$srv['Family: OpenDNS 208.67.222.123'] = '208.67.222.123'
$srv['Family: CleanBrowsing 185.228.168.168'] = '185.228.168.168'
$out = @()
foreach ($k in $srv.Keys) {
  $ip = $srv[$k]; $t = @(); $fail = 0
  foreach ($s in $sites) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try { Resolve-DnsName $s -Server $ip -Type A -DnsOnly -QuickTimeout -ErrorAction Stop | Out-Null; $sw.Stop(); $t += $sw.Elapsed.TotalMilliseconds }
    catch { $fail++ }
  }
  $sw2 = [Diagnostics.Stopwatch]::StartNew()
  try { Resolve-DnsName $sites[0] -Server $ip -Type A -DnsOnly -QuickTimeout -ErrorAction Stop | Out-Null; $sw2.Stop(); $again = [math]::Round($sw2.Elapsed.TotalMilliseconds) } catch { $again = -1 }
  if ($t.Count) { $o = $t | Sort-Object; $med = [math]::Round($o[[int][math]::Floor(($o.Count-1)/2)]); $max = [math]::Round($o[-1]) } else { $med = -1; $max = -1 }
  $out += [pscustomobject]@{ Server = $k; MedianMs = $med; SlowestMs = $max; RepeatMs = $again; Failed = $fail }
}
$out | Format-Table -AutoSize
$line = 'NETTESTDNS ' + (($out | ForEach-Object { ($_.Server -replace ' ','_') + '=' + $_.MedianMs + '/' + $_.SlowestMs + '/' + $_.Failed }) -join ' ')
Write-Host $line -ForegroundColor Green
