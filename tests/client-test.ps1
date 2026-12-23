# Checks what a Windows client can and cannot reach. Changes nothing.
param([string]$HostIP = '192.168.56.40')

$script:fail = 0; $script:pass = 0
function Report($name, $ok) {
    if ($ok) { $script:pass++; "PASS  $name" } else { $script:fail++; "FAIL  $name" }
}
function Test-Port($ip, $port) {
    $c = New-Object Net.Sockets.TcpClient
    try { $c.ConnectAsync($ip, $port).Wait(3000) -and $c.Connected } catch { $false } finally { $c.Close() }
}
function Get-Page($url) { (curl.exe -sk -m 10 $url) -join "`n" }

"Client test, $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"; ''
Report 'Proxmox web panel opens over HTTPS'          ((Get-Page "https://${HostIP}:8006/") -match 'Proxmox Virtual Environment')
Report 'web01 is published on port 8080'             ((Get-Page "http://${HostIP}:8080/") -match 'web01')
Report 'docker01 is published on port 8081'          ((Get-Page "http://${HostIP}:8081/") -match 'docker01')
Report 'SSH to the Proxmox host answers'             (Test-Port $HostIP 22)
Report 'Backup server port is not published'         (-not (Test-Port $HostIP 8007))
Report 'web01 cannot be reached directly'            (-not (Test-Port '10.20.20.10' 80))
Report 'Backup server cannot be reached directly'    (-not (Test-Port '10.10.10.10' 8007))
''; "$script:pass passed, $script:fail failed"
exit [int]($script:fail -gt 0)
