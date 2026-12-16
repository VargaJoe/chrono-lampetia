# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

param(
    [string]$KeyDirectory = "$env:USERPROFILE/.codex/signing/chrono-lampetia"
)
$ErrorActionPreference = 'Stop'
if (Test-Path -LiteralPath $KeyDirectory) { throw 'Key directory already exists; never replace a release signer.' }
$directory = New-Item -ItemType Directory -Path $KeyDirectory
$identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
& icacls.exe $directory.FullName /inheritance:r /grant:r "${identity}:(OI)(CI)F" 'SYSTEM:(OI)(CI)F' | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not protect signing directory ACL.' }
$bytes = New-Object byte[] 48
[System.Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
$password = [Convert]::ToBase64String($bytes)
$secure = ConvertTo-SecureString -String $password -AsPlainText -Force
$protected = ConvertFrom-SecureString -SecureString $secure
[IO.File]::WriteAllText((Join-Path $directory.FullName 'password.dpapi'), $protected)
$old = $env:CHRONO_KEYGEN_PASSWORD
try {
    $env:CHRONO_KEYGEN_PASSWORD = $password
    $keystore = Join-Path $directory.FullName 'lampetia-release.p12'
    & keytool -genkeypair -keystore $keystore -storetype PKCS12 -alias lampetia-release -keyalg RSA -keysize 4096 -validity 10000 -dname 'CN=VargaJoe, O=VargaJoe, C=HU' -storepass:env CHRONO_KEYGEN_PASSWORD -keypass:env CHRONO_KEYGEN_PASSWORD 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Release key generation failed; inspect protected directory without printing passwords.' }
    $certificate = Join-Path $directory.FullName 'release.cer'
    & keytool -exportcert -keystore $keystore -alias lampetia-release -storepass:env CHRONO_KEYGEN_PASSWORD -file $certificate 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Certificate export failed.' }
    $fingerprint = (Get-FileHash -LiteralPath $certificate -Algorithm SHA256).Hash.ToLowerInvariant()
    $metadata = @{application_id='eu.vargajoe.lampetia'; alias='lampetia-release'; certificate_sha256=$fingerprint; algorithm='RSA-4096'; password_storage='Windows DPAPI CurrentUser'; backup_verified=$false}
    $metadata | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $directory.FullName 'public-metadata.json') -Encoding utf8
    $metadata | ConvertTo-Json
} finally {
    $env:CHRONO_KEYGEN_PASSWORD = $old
    $password = $null
    [Array]::Clear($bytes, 0, $bytes.Length)
}
