# Vulnerable Active Directory Lab (corp.local)

Infrastructure-as-code for a small, **intentionally vulnerable** Active Directory
environment, built with Vagrant + PowerShell provisioning. Meant for practising
AD attack paths (Kerberoasting, AS-REP roasting, unconstrained delegation, ACL
abuse, GPP cpassword) end-to-end, from an unauthenticated foothold to Domain
Admin.

> 🔒 **Isolated lab only.** Every machine runs with weak, hard-coded credentials
> and deliberate misconfigurations. There is **no bridged/public network adapter**
> by design. Do **not** expose these VMs to a network you do not fully control,
> do not reuse the credentials, and do not run the attack tooling against
> anything but this lab. You are responsible for keeping it contained.

## Network topology

```
                        corp.local  (10.10.10.0/24, host-only)
                        ┌───────────────────────────────────────────┐
                        │                                             │
             ┌──────────┴──────────┐                                 │
             │  DC01               │  10.10.10.10                     │
             │  Windows Server 2022│  Domain Controller, DNS          │
             │  - Kerberoast SPN   │  Forest/Domain: corp.local       │
             │  - AS-REP user      │                                  │
             │  - weak OU ACLs     │                                  │
             │  - GPP cpassword    │                                  │
             └──────────┬──────────┘                                 │
                        │                                             │
          ┌─────────────┴─────────────┐        ┌────────────────────┴───────┐
          │  SRV01                     │        │  WS01                        │
          │  Windows Server 2022       │        │  Windows 10                  │
          │  10.10.10.20               │        │  10.10.10.30                 │
          │  member server             │        │  domain workstation          │
          │  - UNCONSTRAINED DELEGATION│        │  - low-priv user logon host   │
          └────────────────────────────┘        └──────────────────────────────┘
```

## Hardware requirements

Three VMs run simultaneously. Budget:

| Resource | DC01 | SRV01 | WS01 | Total (lab running) |
| --- | --- | --- | --- | --- |
| RAM | 3 GB | 2 GB | 2 GB | **~7 GB** (host needs 16 GB to be comfortable) |
| vCPU | 2 | 2 | 2 | 6 (host with 4+ physical cores) |
| Disk | ~20 GB | ~15 GB | ~15 GB | **~50 GB free** (base boxes + diffs) |

Plan for **16 GB RAM** and **~60–80 GB free disk** on the host once you add the
downloaded Vagrant base boxes.

## Prerequisites

- [Vagrant](https://www.vagrantup.com/) 2.3+
- [VirtualBox](https://www.virtualbox.org/) 7.x (default provider)
- A reliable connection for the first `vagrant up` (base boxes are several GB)

Boxes used (downloaded automatically):
`gusztavvargadr/windows-server-2022-standard`, `gusztavvargadr/windows-10`.

### Hyper-V instead of VirtualBox

The boxes above also ship Hyper-V variants. To use Hyper-V:
`vagrant up --provider=hyperv`, run the shell as Administrator, and swap the
`private_network` for a Hyper-V internal switch (static-IP private networking
differs on Hyper-V — set the IPs inside `02-join-domain.ps1` / a small network
script instead of via Vagrant). VirtualBox is the path of least resistance.

## Bring the lab up

```bash
vagrant up                 # builds DC01, SRV01, WS01 in order
# DC01 promotes first (reboots), then members join (reboot), then vulns inject.
```

Provisioning order matters and is encoded in the Vagrantfile:
1. `01-install-dc.ps1` – promote DC01, create the `corp.local` forest (reboot)
2. `03-seed-ad.ps1` – OUs, groups, users (weak passwords)
3. vuln scripts on the DC: Kerberoast SPN, AS-REP flag, weak ACLs, GPP cpassword
4. `02-join-domain.ps1` on SRV01/WS01 – DNS + domain join (reboot)
5. `vuln-unconstrained-delegation.ps1` – flag SRV01 for unconstrained delegation

Re-running `vagrant provision` is safe; scripts are written to be idempotent.

### Default lab credentials

| Account | Password | Note |
| --- | --- | --- |
| `CORP\Administrator` | `LabPassw0rd!` | Domain Admin (set at forest creation) |
| `alice.hr` | `Summer2024!` | low-priv foothold |
| `bob.it` | `Winter2024!` | member of `OU-Admins-IT` |
| `dave.dev` | `Spring2024!` | holds weak ACLs (GenericAll OU + DCSync rights) |
| `svc-sql` | `Passw0rd123` | Kerberoastable service account |
| `mgmt-svc` | `Autumn2023!` | AS-REP roastable |
| `ladmin` (GPP) | `SuperSecret2024!` | recoverable from SYSVOL GPP cpassword |

## Vulnerabilities → exploit → detect

| # | Vulnerability | Where | How to exploit | How to detect |
| --- | --- | --- | --- | --- |
| 1 | **Kerberoasting** — SPN on `svc-sql` with a weak password | DC (`vuln-kerberoast.ps1`) | `Rubeus kerberoast /user:svc-sql /nowrap` or Impacket `GetUserSPNs.py corp.local/alice.hr -request` → crack TGS (hashcat `-m 13100`) | Event **4769** (TGS request) with `Ticket Encryption Type 0x17` (RC4) at high volume; honeypot SPN accounts; Microsoft Defender for Identity "suspected Kerberoasting" |
| 2 | **AS-REP Roasting** — `mgmt-svc` has pre-auth disabled | DC (`vuln-asrep.ps1`) | `Rubeus asreproast /user:mgmt-svc /nowrap` or Impacket `GetNPUsers.py corp.local/ -usersfile users.txt -no-pass` → crack (hashcat `-m 18200`) | Event **4768** (AS-REQ) with `Pre-Auth Type 0`; audit for accounts with `DONT_REQ_PREAUTH` (`Get-ADUser -Filter {useraccountcontrol -band 4194304}`) |
| 3 | **Unconstrained Delegation** — on `SRV01` | SRV01 (`vuln-unconstrained-delegation.ps1`) | Compromise SRV01 → `Rubeus monitor`/`triage` to harvest cached TGTs; coerce a privileged account (printer bug `SpoolSample`/PetitPotam) to auth to SRV01, capture the DC machine-account or DA TGT, then `s4u`/`ptt` | Audit `TRUSTED_FOR_DELEGATION` computers (`Get-ADComputer -Filter {TrustedForDelegation -eq $true}`); Event 4769 for the coerced account to SRV01; monitor for coercion (MS-RPRN/EFSRPC) |
| 4 | **Weak ACLs** — `dave.dev` GenericAll on Developers OU + DCSync rights at domain root | DC (`vuln-weak-acl.ps1`) | BloodHound to find the edge → abuse GenericAll (reset passwords / add to group with PowerView `Add-DomainObjectAcl`, `Set-DomainUserPassword`); with the replication rights run DCSync: `secretsdump.py corp.local/dave.dev@dc01 -just-dc` or Mimikatz `lsadump::dcsync /user:krbtgt` | Event **4662** with the replication GUIDs (`1131f6aa…`/`1131f6ad…`); BloodHound/ACL review; Defender for Identity "suspected DCSync" |
| 5 | **GPP cpassword** — `Groups.xml` in SYSVOL | DC (`vuln-gpp-cpassword.ps1`) | Any domain user: read `\\dc01\SYSVOL\...\Groups.xml`, decrypt the `cpassword` (static MS AES key) with `gpp-decrypt` / PowerView `Get-GPPPassword` → `SuperSecret2024!` | Audit SYSVOL for `cpassword=` in GPP XML; Event 4663 on SYSVOL reads; remove legacy GPP (MS14-025) |

See **`attack-path.md`** for the full chained walkthrough from AS-REP to Domain
Admin.

## Testing status

This lab is delivered **as code**. It was **not** booted end-to-end in the build
environment (no nested virtualization available), so treat `vagrant up` as
unverified on your side — expect to debug box versions / WinRM timing on first
run. What *was* verified statically:

- `Vagrantfile` passes `ruby -c` (valid Ruby).
- All 8 PowerShell scripts parse with no errors (PS 7.4 parser) and are clean
  under `PSScriptAnalyzer` with the documented lab ruleset
  (`scripts/PSScriptAnalyzerSettings.psd1`). Run `./check.sh` to reproduce.
- The **GPP `cpassword`** value was generated with the public MS-GPPREF AES-256
  key (UTF-16LE, zero IV, base64) and verified to decrypt back to
  `SuperSecret2024!`. It is in the exact format `gpp-decrypt` / `Get-GPPPassword`
  expect.

Each vulnerability is configured the way it is actually set in AD
(`servicePrincipalName` for Kerberoast, `DONT_REQ_PREAUTH` for AS-REP,
`TRUSTED_FOR_DELEGATION` for unconstrained delegation, the two replication
extended rights for DCSync, GPP XML in SYSVOL). Confirm each on first boot with
the detection queries in the table above.

## Teardown

```bash
vagrant destroy -f
```

## License

MIT — for education and authorized training only.
