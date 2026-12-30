#!/usr/bin/env bash
#
# Static checks for the lab-as-code (no VMs are started).
#   - Vagrantfile Ruby syntax
#   - PowerShell parse check + PSScriptAnalyzer (with lab settings)
#
# Requires: ruby, pwsh (PowerShell 7+) with PSScriptAnalyzer module.
set -u
ROOT="$(cd "$(dirname "$0")" && pwd)"
rc=0

echo "== Vagrantfile syntax =="
if command -v ruby >/dev/null 2>&1; then
  ruby -c "$ROOT/Vagrantfile" || rc=1
else
  echo "ruby not found, skipping"
fi

echo
echo "== PowerShell parse + analyzer =="
if command -v pwsh >/dev/null 2>&1; then
  pwsh -NoProfile -Command "
    \$err=\$null; \$tok=\$null; \$bad=0
    Get-ChildItem '$ROOT/scripts/*.ps1' | ForEach-Object {
      \$null=[System.Management.Automation.Language.Parser]::ParseFile(\$_.FullName,[ref]\$tok,[ref]\$err)
      if (\$err -and \$err.Count){ \$bad++; Write-Host ('PARSE FAIL: '+\$_.Name); \$err|%{Write-Host ('  '+\$_.Message)} }
      else { Write-Host ('parse OK: '+\$_.Name) }
    }
    \$r = Invoke-ScriptAnalyzer -Path '$ROOT/scripts' -Recurse -Settings '$ROOT/scripts/PSScriptAnalyzerSettings.psd1' -Severity Error,Warning
    if (\$r){ \$r|Format-Table -AutoSize; exit 1 } else { Write-Host 'analyzer: clean' }
    if (\$bad -gt 0){ exit 1 }
  " || rc=1
else
  echo "pwsh not found, skipping PowerShell checks"
fi

echo
[ "$rc" -eq 0 ] && echo "ALL STATIC CHECKS PASSED" || echo "STATIC CHECKS FAILED"
exit "$rc"
