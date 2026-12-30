<#
    02-join-domain.ps1
    Point this host's DNS at the DC and join it to corp.local.
    Arg[0] = computer name to set (SRV01 / WS01). Reboots after join.
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$NewName
)

$ErrorActionPreference = "Stop"

$DomainName = "corp.local"
$DcIp       = "10.10.10.10"
$DomainUser = "CORP\Administrator"
$DomainPw   = "LabPassw0rd!"   # the default domain admin password set at forest creation

# --- Make sure we can resolve corp.local by pointing DNS at the DC ----------
# Find the private-network adapter (the 10.10.10.x one) and set its DNS.
Write-Host "[*] Setting DNS to $DcIp on the lab adapter..."
$labIf = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -like "10.10.10.*" } |
    Select-Object -First 1

if ($null -eq $labIf) {
    throw "Could not find the 10.10.10.x lab adapter. Check the private_network config."
}
Set-DnsClientServerAddress -InterfaceIndex $labIf.InterfaceIndex -ServerAddresses $DcIp

# --- Already joined? (idempotent) -------------------------------------------
$cs = Get-CimInstance Win32_ComputerSystem
if ($cs.PartOfDomain -and $cs.Domain -eq $DomainName) {
    Write-Host "[=] Already joined to $DomainName. Nothing to do."
    exit 0
}

# --- Wait for the DC to actually answer before trying to join ---------------
Write-Host "[*] Waiting for DC ($DcIp) to respond on LDAP (389)..."
$deadline = (Get-Date).AddMinutes(10)
do {
    $ok = Test-NetConnection -ComputerName $DcIp -Port 389 -InformationLevel Quiet
    if (-not $ok) { Start-Sleep -Seconds 10 }
} until ($ok -or (Get-Date) -gt $deadline)

if (-not $ok) { throw "DC did not become reachable on LDAP within the timeout." }

# --- Join (and rename in the same step) -------------------------------------
$securePw = ConvertTo-SecureString $DomainPw -AsPlainText -Force
$cred = New-Object System.Management.Automation.PSCredential($DomainUser, $securePw)

Write-Host "[*] Joining $NewName to $DomainName..."
Add-Computer -DomainName $DomainName -Credential $cred -NewName $NewName -Force -Restart
# Reboots here.
