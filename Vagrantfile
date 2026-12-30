# -*- mode: ruby -*-
# vi: set ft=ruby :
#
# Vulnerable Active Directory lab (corp.local).
# Topology: 1 Domain Controller + 1 member server + 1 workstation.
#
#   DC01   10.10.10.10   Windows Server 2022   (corp.local, DNS, ADCS-free)
#   SRV01  10.10.10.20   Windows Server 2022   (member server, unconstrained deleg.)
#   WS01   10.10.10.30   Windows 10            (domain workstation)
#
# All boxes sit on a private host-only network 10.10.10.0/24. There is NO
# bridged/public adapter on purpose: this lab is intentionally insecure and must
# stay isolated. See README.md.
#
# Provider: VirtualBox (default). Hyper-V notes are in README.md.

Vagrant.configure("2") do |config|
  # Shared provisioning timeout: AD promotion + reboots are slow.
  config.vm.boot_timeout = 600
  config.winrm.timeout   = 600
  config.winrm.retry_limit = 60

  # ---------------------------------------------------------------------------
  # Domain Controller
  # ---------------------------------------------------------------------------
  config.vm.define "dc01" do |dc|
    dc.vm.box = "gusztavvargadr/windows-server-2022-standard"
    dc.vm.hostname = "DC01"
    dc.vm.communicator = "winrm"

    dc.vm.network "private_network", ip: "10.10.10.10"

    dc.vm.provider "virtualbox" do |vb|
      vb.name   = "ad-lab-dc01"
      vb.memory = 3072
      vb.cpus   = 2
      vb.gui    = false
    end

    # Step 1: promote to DC and create the corp.local forest. This reboots.
    dc.vm.provision "install-dc", type: "shell",
      path: "scripts/01-install-dc.ps1",
      reboot: true

    # Step 2: wait for AD DS to be ready, then seed OUs/users/groups.
    dc.vm.provision "seed-ad", type: "shell",
      path: "scripts/03-seed-ad.ps1"

    # Step 3: inject the vulnerabilities (each in its own script).
    dc.vm.provision "vuln-kerberoast",   type: "shell", path: "scripts/vuln-kerberoast.ps1"
    dc.vm.provision "vuln-asrep",        type: "shell", path: "scripts/vuln-asrep.ps1"
    dc.vm.provision "vuln-weak-acl",     type: "shell", path: "scripts/vuln-weak-acl.ps1"
    dc.vm.provision "vuln-gpp-cpassword", type: "shell", path: "scripts/vuln-gpp-cpassword.ps1"
  end

  # ---------------------------------------------------------------------------
  # Member server (unconstrained delegation target)
  # ---------------------------------------------------------------------------
  config.vm.define "srv01" do |srv|
    srv.vm.box = "gusztavvargadr/windows-server-2022-standard"
    srv.vm.hostname = "SRV01"
    srv.vm.communicator = "winrm"

    srv.vm.network "private_network", ip: "10.10.10.20"

    srv.vm.provider "virtualbox" do |vb|
      vb.name   = "ad-lab-srv01"
      vb.memory = 2048
      vb.cpus   = 2
      vb.gui    = false
    end

    # Point DNS at the DC and join corp.local. This reboots.
    srv.vm.provision "join-domain", type: "shell",
      path: "scripts/02-join-domain.ps1",
      args: ["SRV01"],
      reboot: true

    # Unconstrained delegation must be set on the DC against SRV01's computer
    # object; see vuln-unconstrained-delegation.ps1 which runs here and calls
    # back to the DC via the domain.
    srv.vm.provision "vuln-unconstrained", type: "shell",
      path: "scripts/vuln-unconstrained-delegation.ps1"
  end

  # ---------------------------------------------------------------------------
  # Workstation
  # ---------------------------------------------------------------------------
  config.vm.define "ws01" do |ws|
    ws.vm.box = "gusztavvargadr/windows-10"
    ws.vm.hostname = "WS01"
    ws.vm.communicator = "winrm"

    ws.vm.network "private_network", ip: "10.10.10.30"

    ws.vm.provider "virtualbox" do |vb|
      vb.name   = "ad-lab-ws01"
      vb.memory = 2048
      vb.cpus   = 2
      vb.gui    = false
    end

    ws.vm.provision "join-domain", type: "shell",
      path: "scripts/02-join-domain.ps1",
      args: ["WS01"],
      reboot: true
  end
end
