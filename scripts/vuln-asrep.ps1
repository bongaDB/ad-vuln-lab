<#
    vuln-asrep.ps1
    VULNERABILITY: AS-REP Roasting.

    When a user has "Do not require Kerberos preauthentication"
    (UF_DONT_REQUIRE_PREAUTH) set, the KDC will hand out an AS-REP containing a
    blob encrypted with the user's password hash, to *anyone* who asks -- no
    valid credentials needed. That blob can be cracked offline.

    mgmt-svc (password Autumn2023!) is flagged here.
#>

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

$sam = "mgmt-svc"

# DoesNotRequirePreAuth is the friendly AD cmdlet switch for the
# UF_DONT_REQUIRE_PREAUTH (0x400000) userAccountControl flag.
Set-ADAccountControl -Identity $sam -DoesNotRequirePreAuth $true

$uac = (Get-ADUser -Identity $sam -Properties userAccountControl).userAccountControl
Write-Host "[+] $sam is now AS-REP roastable (userAccountControl=$uac)."
Write-Host "    Verify the 0x400000 bit is set: $([bool]($uac -band 0x400000))"
