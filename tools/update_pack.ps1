#Requires -Version 5.1
<#
.SYNOPSIS
Atualiza o L4D2 Multislots Pack diretamente do GitHub (Medinork/l4d2-multislots-pack),
preservando l4d2_path.txt e logs_sessao/, e executa setup_l4d2_multislots.ps1 automaticamente.
#>
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RootDir = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$ZipUrl  = "https://github.com/Medinork/l4d2-multislots-pack/archive/refs/heads/main.zip"
$TmpDir  = Join-Path $env:TEMP ("l4d2_pack_update_" + [guid]::NewGuid().ToString("N"))
$ZipFile = Join-Path $TmpDir "main.zip"

try {
    New-Item -ItemType Directory -Force -Path $TmpDir | Out-Null
    Write-Host "[1/3] Baixando versao mais recente do GitHub..." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $ZipUrl -OutFile $ZipFile -UseBasicParsing

    Write-Host "[2/3] Extraindo atualizacoes (preservando l4d2_path.txt e logs_sessao/)..." -ForegroundColor Yellow
    $extractDir = Join-Path $TmpDir "extracted"
    Expand-Archive -Path $ZipFile -DestinationPath $extractDir -Force

    $innerRoot = Get-ChildItem -Path $extractDir -Directory | Select-Object -First 1
    if (-not $innerRoot) {
        throw "Estrutura inesperada no ZIP baixado."
    }

    $skipNames = @("l4d2_path.txt", "logs_sessao", "l4d2_multislots_staging", "addons_amigos", "_downloads", ".git")
    $items = Get-ChildItem -Path $innerRoot.FullName -Force
    foreach ($item in $items) {
        if ($skipNames -contains $item.Name) { continue }
        $dest = Join-Path $RootDir $item.Name
        if ($item.PSIsContainer) {
            Copy-Item -Path $item.FullName -Destination $RootDir -Recurse -Force
        } else {
            Copy-Item -Path $item.FullName -Destination $dest -Force
        }
    }

    Write-Host "[3/3] Executando setup_l4d2_multislots.ps1 para recompilar e atualizar o staging..." -ForegroundColor Cyan
    $setupScript = Join-Path $RootDir "setup_l4d2_multislots.ps1"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $setupScript
    if ($LASTEXITCODE -ne 0) {
        throw "O setup retornou erro ($LASTEXITCODE)."
    }

    Write-Host "`n[OK] Pacote atualizado com sucesso! Abra Jogar_L4D2_Multislots.bat para jogar." -ForegroundColor Green
}
finally {
    if (Test-Path $TmpDir) {
        Remove-Item -Path $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
