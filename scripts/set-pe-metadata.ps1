<#
.SYNOPSIS
Stamps product, version and description metadata on the Windows release executable.

.DESCRIPTION
Lute appends its bytecode bundle after the PE image. rcedit rewrites the PE resource section and
drops that appended payload, so the script extracts the payload first and appends it again after
rcedit has written the version resource.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Path,

    [Parameter(Mandatory = $true)]
    [string]$Version,

    [Parameter(Mandatory = $true)]
    [string]$Rcedit
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ($Version -notmatch '^\d+\.\d+\.\d+$') {
    throw "Version must have three numeric components (for example 1.1.0), got '$Version'."
}

$magic = [System.Text.Encoding]::ASCII.GetBytes("LUTEBYTE")

function Get-LutePayloadLength([byte[]]$Bytes) {
    if ($Bytes.Length -lt ($magic.Length + 4)) {
        throw "The executable is too small to contain a Lute payload."
    }

    for ($index = 0; $index -lt $magic.Length; $index += 1) {
        if ($Bytes[$Bytes.Length - $magic.Length + $index] -ne $magic[$index]) {
            throw "The executable does not end with a LUTEBYTE payload. Refusing to modify it."
        }
    }

    $cursor = $Bytes.Length - $magic.Length
    $entryLength = [BitConverter]::ToUInt32($Bytes, $cursor - 4)
    $entryStart = $cursor - 4 - [int]$entryLength
    if ($entryStart -lt 20) {
        throw "The Lute payload metadata is invalid."
    }

    $compressedSize = [BitConverter]::ToUInt64($Bytes, $entryStart - 20)
    if ($compressedSize -gt [int]::MaxValue) {
        throw "The Lute payload size is invalid."
    }

    $payloadStart = $entryStart - 20 - [int]$compressedSize
    if ($payloadStart -lt 0) {
        throw "The Lute payload start is invalid."
    }

    return $Bytes.Length - $payloadStart
}

$resolved = (Resolve-Path -LiteralPath $Path).Path
$rceditPath = (Resolve-Path -LiteralPath $Rcedit).Path
$original = [System.IO.File]::ReadAllBytes($resolved)
$payloadLength = Get-LutePayloadLength $original
$payload = New-Object byte[] $payloadLength
[System.Array]::Copy($original, $original.Length - $payloadLength, $payload, 0, $payloadLength)

$temporary = "$resolved.rcedit"
try {
    Copy-Item -LiteralPath $resolved -Destination $temporary -Force

    $arguments = @(
        $temporary,
        "--set-product-version", $Version,
        "--set-file-version", $Version,
        "--set-version-string", "ProductName", "sherpa",
        "--set-version-string", "FileDescription", "Luau CLI orchestrator and toolchain manager",
        "--set-version-string", "CompanyName", "sherpa contributors",
        "--set-version-string", "LegalCopyright", "MIT",
        "--set-version-string", "OriginalFilename", "sherpa.exe",
        "--set-version-string", "InternalName", "sherpa"
    )

    $output = & $rceditPath @arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "rcedit failed with exit code ${LASTEXITCODE}: $($output -join [Environment]::NewLine)"
    }

    $patched = [System.IO.File]::ReadAllBytes($temporary)
    $final = New-Object byte[] ($patched.Length + $payload.Length)
    [System.Array]::Copy($patched, 0, $final, 0, $patched.Length)
    [System.Array]::Copy($payload, 0, $final, $patched.Length, $payload.Length)
    [System.IO.File]::WriteAllBytes($resolved, $final)
} finally {
    if (Test-Path -LiteralPath $temporary) {
        Remove-Item -LiteralPath $temporary -Force
    }
}

$info = (Get-Item -LiteralPath $resolved).VersionInfo
if (
    $info.ProductName -ne "sherpa" -or
    $info.ProductVersion -ne $Version -or
    $info.FileVersion -ne $Version -or
    $info.CompanyName -ne "sherpa contributors" -or
    $info.FileDescription -ne "Luau CLI orchestrator and toolchain manager" -or
    $info.OriginalFilename -ne "sherpa.exe"
) {
    throw "The PE metadata was not written correctly."
}

Write-Host "stamped sherpa $Version metadata on $resolved"
