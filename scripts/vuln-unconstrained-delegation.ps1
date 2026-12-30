<#
    vuln-unconstrained-delegation.ps1
    VULNERABILITY: Unconstrained Kerberos Delegation.

    A computer trusted for unconstrained delegation caches the TGT of every
    user who authenticates to a service on it. An attacker who compromises such
    a host (or coerces a privileged account to authenticate to it, e.g. the
    printer bug / PetitPotam) can extract those TGTs -- including a Domain
    Admin's or the DC computer account's -- and impersonate them.

    This sets TRUSTED_FOR_DELEGATION on SRV01's computer object.

    Runs on SRV01 (needs RSAT AD cmdlets + a domain credential to edit the
    computer object in the directory).
#>

$ErrorActionPreference = "Stop"

$DomainUser = "CORP\Administrator"
$DomainPw   = "LabPassw0rd!"
$Target     = "SRV01"

$securePw = ConvertTo-SecureString $DomainPw -AsPlainText -Force
$cred = New-Object System.Management.Automation.PSCredential($DomainUser, $securePw)

# RSAT AD PowerShell may not be present on a member server by default; install
# the feature if the module is missing.
if (-not (Get-Module -ListAvailable -Name ActiveDirectory)) {
    Write-Host "[*] Installing RSAT AD PowerShell on $Target..."
    # Server SKU: feature name RSAT-AD-PowerShell.
    Install-WindowsFeature -Name RSAT-AD-PowerShell -ErrorAction Stop | Out-Null
}
Import-Module ActiveDirectory

# Set the TrustedForDelegation flag on the computer object, authenticating to
# the DC with domain admin (lab convenience; a real attacker would need an
# account with write access to the object's userAccountControl).
Write-Host "[*] Enabling unconstrained delegation on $Target..."
Set-ADComputer -Identity $Target -TrustedForDelegation $true -Credential $cred -Server "dc01.corp.local"

$uac = (Get-ADComputer -Identity $Target -Properties userAccountControl -Credential $cred -Server "dc01.corp.local").userAccountControl
Write-Host "[+] $Target TrustedForDelegation set (userAccountControl=$uac)."
Write-Host "    0x80000 (TRUSTED_FOR_DELEGATION) present: $([bool]($uac -band 0x80000))"
