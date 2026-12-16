# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

param(
    [Parameter(Mandatory=$true)][string]$BackupDirectory,
    [string]$KeyDirectory = "$env:USERPROFILE/.codex/signing/chrono-lampetia",
    [SecureString]$Passphrase
)
$ErrorActionPreference = 'Stop'
$destination = [IO.Path]::GetFullPath($BackupDirectory)
$repository = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
if ($destination.StartsWith($repository, [StringComparison]::OrdinalIgnoreCase)) { throw 'Choose an offline backup location outside the repository.' }
if (Test-Path -LiteralPath $destination) { throw 'Backup destination already exists; no overwrite is allowed.' }
if (-not $Passphrase) { $Passphrase = Read-Host 'Choose a strong recovery passphrase; retain it separately from the backup' -AsSecureString }
if ($Passphrase.Length -lt 16) { throw 'Use a recovery passphrase of at least 16 characters.' }
$metadata = Get-Content -LiteralPath (Join-Path $KeyDirectory 'public-metadata.json') -Raw | ConvertFrom-Json
$localSecret = Get-Content -LiteralPath (Join-Path $KeyDirectory 'password.dpapi') -Raw | ConvertTo-SecureString
$oldSource = $env:CHRONO_SOURCE_PASSWORD
$oldBackup = $env:CHRONO_BACKUP_PASSWORD
try {
    $env:CHRONO_SOURCE_PASSWORD = ([PSCredential]::new('local', $localSecret)).GetNetworkCredential().Password
    $env:CHRONO_BACKUP_PASSWORD = ([PSCredential]::new('backup', $Passphrase)).GetNetworkCredential().Password
    New-Item -ItemType Directory -Path $destination | Out-Null
    $backup = Join-Path $destination 'lampetia-release-backup.p12'
    & keytool -importkeystore -srckeystore (Join-Path $KeyDirectory 'lampetia-release.p12') -srcstoretype PKCS12 -srcstorepass:env CHRONO_SOURCE_PASSWORD -srcalias $metadata.alias -destkeystore $backup -deststoretype PKCS12 -deststorepass:env CHRONO_BACKUP_PASSWORD -destkeypass:env CHRONO_BACKUP_PASSWORD -destalias $metadata.alias -noprompt 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Encrypted backup export failed.' }
    $certificate = Join-Path $destination 'release.cer'
    & keytool -exportcert -keystore $backup -alias $metadata.alias -storepass:env CHRONO_BACKUP_PASSWORD -file $certificate 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Backup could not be reopened with the recovery passphrase.' }
    $fingerprint = (Get-FileHash -LiteralPath $certificate -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($fingerprint -ne $metadata.certificate_sha256) { throw 'Backup certificate mismatch.' }
    @{application_id=$metadata.application_id; alias=$metadata.alias; certificate_sha256=$fingerprint; backup_reopened=$true; requires_dpapi=$false} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $destination 'public-metadata.json') -Encoding utf8
    'Encrypted backup reopened successfully; certificate matches. Retain the chosen passphrase separately.'
} finally {
    $env:CHRONO_SOURCE_PASSWORD = $oldSource
    $env:CHRONO_BACKUP_PASSWORD = $oldBackup
}
