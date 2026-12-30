<#
    01-install-dc.ps1
    Promote DC01 to the first domain controller of a new forest: corp.local.
    Runs as SYSTEM via Vagrant WinRM. Reboots afterwards (reboot:true in the
    Vagrantfile handles the restart and re-run coordination).
#>

$ErrorActionPreference = "Stop"

$DomainName    = "corp.local"
$NetbiosName   = "CORP"
# Lab-only DSRM / domain password. Intentionally weak; this box is isolated.
$SafeModePw    = "LabPassw0rd!"

Write-Host "[*] Setting static-ish DNS and hostname context for DC01..."

# If AD DS is already installed and this host is already a DC, skip (idempotent
# across Vagrant re-provisions).
$feature = Get-WindowsFeature -Name AD-Domain-Services
if ($feature.Installed) {
    try {
        $sysroot = Get-ADDomain -ErrorAction Stop
        Write-Host "[=] Already a DC for $($sysroot.DNSRoot). Nothing to do."
        exit 0
    } catch {
        Write-Host "[*] AD-DS feature present but domain not reachable yet; continuing promotion."
    }
}

Write-Host "[*] Installing AD DS + management tools..."
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools | Out-Null

Write-Host "[*] Promoting to new forest $DomainName (this triggers a reboot)..."
$securePw = ConvertTo-SecureString $SafeModePw -AsPlainText -Force

Import-Module ADDSDeployment

Install-ADDSForest `
    -DomainName $DomainName `
    -DomainNetbiosName $NetbiosName `
    -SafeModeAdministratorPassword $securePw `
    -InstallDns `
    -DomainMode "WinThreshold" `
    -ForestMode "WinThreshold" `
    -NoRebootOnCompletion:$false `
    -Force

# Install-ADDSForest reboots the machine; execution does not continue past here.
