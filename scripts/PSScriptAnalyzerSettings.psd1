# PSScriptAnalyzer settings for this lab.
#
# This is an INTENTIONALLY VULNERABLE lab provisioned by Vagrant. Several
# analyzer rules fight the whole point of the project and are suppressed on
# purpose. Everything NOT listed here still applies, so the linter still catches
# real mistakes (undefined vars, bad cmdlet usage, parse issues, etc.).
#
# Suppressed and why:
#   PSAvoidUsingWriteHost
#       Provisioning scripts run non-interactively under Vagrant WinRM; Write-Host
#       is the correct way to surface progress in the provisioner output.
#   PSAvoidUsingConvertToSecureStringWithPlainText / PSAvoidUsingPlainTextForPassword
#       Lab credentials are deliberately hard-coded and weak so `vagrant up` is
#       fully unattended. Using secure vaults here would defeat the lab.
#   PSUseShouldProcessForStateChangingFunctions
#       Internal New-* helper functions don't need -WhatIf/-Confirm in a lab.

@{
    ExcludeRules = @(
        'PSAvoidUsingWriteHost',
        'PSAvoidUsingConvertToSecureStringWithPlainText',
        'PSAvoidUsingPlainTextForPassword',
        'PSUseShouldProcessForStateChangingFunctions'
    )
}
