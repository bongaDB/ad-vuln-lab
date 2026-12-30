<#
    vuln-kerberoast.ps1
    VULNERABILITY: Kerberoasting.

    Any domain user can request a Kerberos service ticket (TGS) for an account
    that has an SPN set. The TGS is encrypted with the NTLM hash of the service
    account's password, so an attacker can request it and crack it offline.
    svc-sql has a human-chosen, weak password (Passw0rd123) -> crackable.

    This script just registers an SPN on svc-sql. The weak password was set in
    03-seed-ad.ps1.
#>

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

$sam = "svc-sql"
$spn = "MSSQLSvc/srv01.corp.local:1433"

$user = Get-ADUser -Identity $sam -Properties ServicePrincipalName

if ($user.ServicePrincipalName -contains $spn) {
    Write-Host "[=] SPN $spn already present on $sam"
} else {
    Set-ADUser -Identity $sam -ServicePrincipalNames @{Add = $spn}
    Write-Host "[+] Registered SPN $spn on $sam (now Kerberoastable)"
}

# Belt-and-suspenders: make sure the account is not configured to require
# AES-only, so an RC4 (type 23) ticket can be requested and cracked faster.
# Clearing msDS-SupportedEncryptionTypes lets the KDC fall back to RC4-HMAC.
Set-ADUser -Identity $sam -Replace @{ "msDS-SupportedEncryptionTypes" = 4 } -ErrorAction SilentlyContinue
Write-Host "[+] Set svc-sql to allow RC4 service tickets (easier offline crack)."
