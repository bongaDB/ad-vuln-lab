<#
    03-seed-ad.ps1
    Build a small-but-realistic directory: OUs, groups, and users, so there is
    an actual path to walk from a low-priv user up to Domain Admin. Runs on DC01
    after promotion. Idempotent.

    User layout (passwords are intentionally weak / guessable for lab use):
      alice.hr      - low-priv foothold user (HR)         Password: Summer2024!
      bob.it        - IT support, member of a delegated OU-admin group
      svc-sql       - service account (kerberoastable)    Password: Passw0rd123   (weak)
      mgmt-svc      - service account, AS-REP roastable    Password: Autumn2023!
      dave.dev      - developer, has weak ACL over an OU (set in vuln-weak-acl)
#>

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

# Wait until AD web services are up (can lag after a reboot).
$deadline = (Get-Date).AddMinutes(10)
do {
    try { Get-ADDomain -ErrorAction Stop | Out-Null; $adUp = $true }
    catch { $adUp = $false; Start-Sleep -Seconds 10 }
} until ($adUp -or (Get-Date) -gt $deadline)
if (-not $adUp) { throw "AD DS web services did not come up in time." }

$domain = Get-ADDomain
$base   = $domain.DistinguishedName   # DC=corp,DC=local

function New-LabOU($name, $parent) {
    $dn = "OU=$name,$parent"
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$name'" -SearchBase $parent -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $name -Path $parent -ProtectedFromAccidentalDeletion:$false
        Write-Host "[+] Created OU $dn"
    } else {
        Write-Host "[=] OU $dn already exists"
    }
    return $dn
}

function New-LabUser {
    param($Sam, $Display, $Password, $OU, [switch]$NeverExpire)
    if (Get-ADUser -Filter "SamAccountName -eq '$Sam'" -ErrorAction SilentlyContinue) {
        Write-Host "[=] User $Sam already exists"
        return
    }
    $pw = ConvertTo-SecureString $Password -AsPlainText -Force
    New-ADUser -SamAccountName $Sam -Name $Display -DisplayName $Display `
        -AccountPassword $pw -Enabled $true -Path $OU `
        -PasswordNeverExpires:$NeverExpire -UserPrincipalName "$Sam@$($domain.DNSRoot)"
    Write-Host "[+] Created user $Sam"
}

# --- OU structure -----------------------------------------------------------
$ouCorp  = New-LabOU "Corp"        $base
$ouHR    = New-LabOU "HR"          $ouCorp
$ouIT    = New-LabOU "IT"          $ouCorp
$ouDev   = New-LabOU "Developers"  $ouCorp
$ouSvc   = New-LabOU "ServiceAccounts" $ouCorp

# --- Groups -----------------------------------------------------------------
foreach ($g in @("OU-Admins-IT", "AppAdmins")) {
    if (-not (Get-ADGroup -Filter "Name -eq '$g'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path $ouIT
        Write-Host "[+] Created group $g"
    }
}

# --- Users ------------------------------------------------------------------
New-LabUser -Sam "alice.hr"  -Display "Alice HR"     -Password "Summer2024!"  -OU $ouHR
New-LabUser -Sam "bob.it"    -Display "Bob IT"       -Password "Winter2024!"  -OU $ouIT
New-LabUser -Sam "dave.dev"  -Display "Dave Dev"     -Password "Spring2024!"  -OU $ouDev
New-LabUser -Sam "svc-sql"   -Display "SQL Service"  -Password "Passw0rd123"  -OU $ouSvc -NeverExpire
New-LabUser -Sam "mgmt-svc"  -Display "Mgmt Service" -Password "Autumn2023!"  -OU $ouSvc -NeverExpire

# bob.it belongs to the IT OU-admin group (used by the weak-ACL chain).
Add-ADGroupMember -Identity "OU-Admins-IT" -Members "bob.it" -ErrorAction SilentlyContinue

Write-Host "[*] Directory seeded."
