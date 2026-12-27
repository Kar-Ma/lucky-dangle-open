# Authenticode-signs one file with Azure Artifact Signing. Tauri calls this
# for every PE it bundles — the app exe and then the NSIS installer — via
# `bundle.windows.signCommand`, BEFORE the updater's minisign signature is
# computed, which is the only order that keeps latest.json's signature valid.
#
# A script rather than an inline signCommand because Tauri splits that string
# on spaces, and the description that Windows shows in the UAC prompt
# ("Lucky Dangle") has one.
#
# Credentials: AZURE_CLIENT_ID / AZURE_CLIENT_SECRET / AZURE_TENANT_ID in the
# environment — the CI app registration, which holds only the
# "Artifact Signing Certificate Profile Signer" role. The account, profile
# and endpoint are not secrets; they identify which certificate signs.
param(
  [Parameter(Mandatory = $true)][string]$File
)
$ErrorActionPreference = "Stop"

$endpoint = "https://neu.codesigning.azure.net"   # North Europe, where the account lives
$account  = "karthikmahadevan"
$profile  = "luckydangle"

Write-Host "Signing $File"
artifact-signing-cli -e $endpoint -a $account -c $profile -d "Lucky Dangle" $File
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
