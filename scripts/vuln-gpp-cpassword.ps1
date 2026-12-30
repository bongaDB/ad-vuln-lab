<#
    vuln-gpp-cpassword.ps1
    VULNERABILITY: Group Policy Preferences (GPP) cpassword.

    Old GPP features (local users, mapped drives, scheduled tasks, services)
    could store a password in the GPP XML in SYSVOL. The password is AES-256
    encrypted, but Microsoft PUBLISHED the static AES key (MS-GPPREF), so anyone
    who can read SYSVOL (any authenticated user) can decrypt it. Patched in
    MS14-025 for creating new ones, but legacy XML left in SYSVOL is still
    readable and still crackable.

    This drops a Groups.xml into SYSVOL containing a cpassword that decrypts to
    "SuperSecret2024!" for a local admin account "ladmin". It emulates a GPP
    left behind by an admin.

    gpp-decrypt / Get-GPPPassword will recover it.
#>

$ErrorActionPreference = "Stop"

# cpassword below decrypts to: SuperSecret2024!
# Generated with the public MS-GPPREF AES-256 key (zero IV, UTF-16LE plaintext,
# base64). Verified to round-trip and to be recoverable with gpp-decrypt /
# Get-GPPPassword. See README "Testing status".
$cpassword = "T7buX2g4k4hkVLB87PEmztB/yODw2uh2aLwN/rUwUtlTKYepMt3f64UAKHhqDagA"

$sysvolPolicies = "C:\Windows\SYSVOL\sysvol\corp.local\Policies"

# Use an existing GPO folder if present, else a stable fake GUID folder.
$gpoGuid = "{31B2F340-016D-11D2-945F-00C04FB984F9}"   # Default Domain Policy GUID
$prefDir = Join-Path $sysvolPolicies "$gpoGuid\Machine\Preferences\Groups"

New-Item -ItemType Directory -Path $prefDir -Force | Out-Null

$uid = [guid]::NewGuid().ToString("B").ToUpper()
$xml = @"
<?xml version="1.0" encoding="utf-8"?>
<Groups clsid="{3125E937-EB16-4b4c-9934-544FC6D24D26}">
  <User clsid="{DF5F1855-51E5-4d24-8B1A-D9BDE98BA1D1}"
        name="ladmin"
        image="2"
        changed="2024-01-15 12:00:00"
        uid="$uid">
    <Properties action="U"
                newName=""
                fullName="Local Admin"
                description="lab local admin pushed via GPP"
                cpassword="$cpassword"
                changeLogon="0"
                noChange="1"
                neverExpires="1"
                acctDisabled="0"
                userName="ladmin" />
  </User>
</Groups>
"@

$xml | Out-File -FilePath (Join-Path $prefDir "Groups.xml") -Encoding UTF8
Write-Host "[+] Dropped GPP Groups.xml with cpassword into SYSVOL:"
Write-Host "    $prefDir\Groups.xml"
Write-Host "    Decrypts to: SuperSecret2024! (account: ladmin)"
