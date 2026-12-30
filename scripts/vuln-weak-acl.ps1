<#
    vuln-weak-acl.ps1
    VULNERABILITY: Weak / dangerous ACLs.

    Two misconfigured ACEs are planted:

    1. dave.dev is granted GenericAll over the Developers OU. GenericAll on an
       OU lets dave fully control every object inside it (reset passwords, edit
       group membership of objects in that OU, etc.) -- a common lateral/priv
       path discovered with BloodHound.

    2. dave.dev is granted the two extended rights needed for DCSync at the
       domain root:
         - DS-Replication-Get-Changes          (1131f6aa-9c07-11d1-f79f-00c04fc2dcd2)
         - DS-Replication-Get-Changes-All       (1131f6ad-9c07-11d1-f79f-00c04fc2dcd2)
       With both, dave can run secretsdump/Mimikatz DCSync and pull the krbtgt
       and Administrator hashes -> full domain compromise. This is the final
       escalation in attack-path.md.

    Done with dsacls so the ACEs look exactly like a real-world misconfiguration.
#>

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

$domain = Get-ADDomain
$base   = $domain.DistinguishedName
$ntId   = "$($domain.NetBIOSName)\dave.dev"

# --- 1. GenericAll on the Developers OU -------------------------------------
$devOU = "OU=Developers,OU=Corp,$base"
Write-Host "[*] Granting GenericAll to $ntId on $devOU ..."
# dsacls syntax: dsacls <object> /G <trustee>:<perm>
#   GA = Generic All
& dsacls $devOU /G "${ntId}:GA" | Out-Null
Write-Host "[+] GenericAll granted on Developers OU."

# --- 2. DCSync rights at the domain root ------------------------------------
# dsacls accepts the extended-right GUIDs with the /G ...;<guid> form.
$getChanges    = "1131f6aa-9c07-11d1-f79f-00c04fc2dcd2"
$getChangesAll = "1131f6ad-9c07-11d1-f79f-00c04fc2dcd2"

Write-Host "[*] Granting DCSync replication rights to $ntId on $base ..."
& dsacls $base /G "${ntId}:CA;$getChanges"    | Out-Null
& dsacls $base /G "${ntId}:CA;$getChangesAll" | Out-Null
Write-Host "[+] DCSync (Get-Changes + Get-Changes-All) granted to dave.dev."

Write-Host "[*] Weak ACLs planted. Hunt them with: BloodHound (ACL edges) or"
Write-Host "    PowerView Get-ObjectAcl / Get-DomainObjectAcl."
