[CmdletBinding()]
param(
    [string] $AssemblerPath,
    [string] $IncludeDirectory
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

if (-not $AssemblerPath) {
    $command = Get-Command 'avrasm2.exe' -CommandType Application -ErrorAction SilentlyContinue
    if ($command) {
        $AssemblerPath = $command.Source
    } elseif (${env:ProgramFiles(x86)}) {
        $AssemblerPath = Join-Path ${env:ProgramFiles(x86)} 'Labcenter Electronics/Proteus 8 Professional/Tools/AVRASM/avrasm2.exe'
    }
}
if (-not $AssemblerPath -or -not (Test-Path -LiteralPath $AssemblerPath -PathType Leaf)) {
    throw 'AVRASM2 was not found. Put avrasm2.exe on PATH or specify -AssemblerPath.'
}
$assembler = (Get-Item -LiteralPath $AssemblerPath).FullName

if (-not $IncludeDirectory) {
    $IncludeDirectory = Join-Path (Split-Path -Parent $assembler) 'Appnotes'
}
if (-not (Test-Path -LiteralPath (Join-Path $IncludeDirectory 'm8def.inc') -PathType Leaf)) {
    throw "m8def.inc was not found in '$IncludeDirectory'. Specify -IncludeDirectory."
}
$includePath = (Get-Item -LiteralPath $IncludeDirectory).FullName

$repository = Split-Path -Parent $PSScriptRoot
$source = Join-Path $repository 'firmware/main.asm'
$buildDirectory = Join-Path $repository 'build'
New-Item -ItemType Directory -Path $buildDirectory -Force | Out-Null
$hex = Join-Path $buildDirectory 'ws2812-controller.hex'
$temporaryHex = Join-Path $buildDirectory ([IO.Path]::GetRandomFileName() + '.hex')

Push-Location -LiteralPath $buildDirectory
try {
    & $assembler -fI -I $includePath -o $temporaryHex $source
    if ($LASTEXITCODE -ne 0) {
        throw "AVRASM2 failed with exit code $LASTEXITCODE."
    }
    if (-not (Test-Path -LiteralPath $temporaryHex -PathType Leaf)) {
        throw 'AVRASM2 did not produce the expected HEX file.'
    }
    Move-Item -LiteralPath $temporaryHex -Destination $hex -Force
    Write-Output "Firmware built at $hex"
} finally {
    Pop-Location
    if (Test-Path -LiteralPath $temporaryHex -PathType Leaf) {
        Remove-Item -LiteralPath $temporaryHex
    }
}
