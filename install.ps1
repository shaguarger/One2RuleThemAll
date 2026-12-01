# Copies the addon into the WoW Forever AddOns folder (re-run after every change, then /reload in game).
param([string]$WowPath = 'C:\Program Files (x86)\World of Warcraft\_forever_')

$src = Join-Path $PSScriptRoot 'One2RuleThemAll'
$dst = Join-Path $WowPath 'Interface\AddOns\One2RuleThemAll'
New-Item -ItemType Directory -Force $dst | Out-Null
Copy-Item -Path (Join-Path $src '*') -Destination $dst -Recurse -Force
Write-Host "Installed to $dst"
