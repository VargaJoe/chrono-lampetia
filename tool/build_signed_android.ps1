# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

param(
    [Parameter(Mandatory=$true)][string]$Source,
    [string]$KeyDirectory = "$env:USERPROFILE/.codex/signing/chrono-lampetia"
)
$ErrorActionPreference = 'Stop'
$metadata = Get-Content -LiteralPath (Join-Path $KeyDirectory 'public-metadata.json') -Raw | ConvertFrom-Json
$secure = Get-Content -LiteralPath (Join-Path $KeyDirectory 'password.dpapi') -Raw | ConvertTo-SecureString
$password = ([PSCredential]::new('release-key', $secure)).GetNetworkCredential().Password
$names = @('APPLICATION_ID','KEYSTORE','KEY_ALIAS','STORE_PASSWORD','KEY_PASSWORD','CERT_SHA256')
$old = @{}
foreach ($name in $names) { $old[$name] = [Environment]::GetEnvironmentVariable("CHRONO_ANDROID_$name", 'Process') }
try {
    $env:CHRONO_ANDROID_APPLICATION_ID = $metadata.application_id
    $env:CHRONO_ANDROID_KEYSTORE = (Resolve-Path -LiteralPath (Join-Path $KeyDirectory 'lampetia-release.p12')).Path
    $env:CHRONO_ANDROID_KEY_ALIAS = $metadata.alias
    $env:CHRONO_ANDROID_STORE_PASSWORD = $password
    $env:CHRONO_ANDROID_KEY_PASSWORD = $password
    $env:CHRONO_ANDROID_CERT_SHA256 = $metadata.certificate_sha256
    if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = "$env:LOCALAPPDATA/Android/Sdk" }
    python (Join-Path $PSScriptRoot 'release.py') build --source $Source --platform android
    $result = $LASTEXITCODE
} finally {
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable("CHRONO_ANDROID_$name", $old[$name], 'Process') }
    $password = $null
}
exit $result
