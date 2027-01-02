#Requires -Version 5.1
param(
    [string]$L4D2Path = "",
    [switch]$SkipL4D2Check,
    [switch]$KeepDownloads
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

Write-Host "=== Setup L4D2 Multislots Plug & Play ===" -ForegroundColor Cyan

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ManifestPath = Join-Path $RootDir "manifest.json"
$StagingDir = Join-Path $RootDir "l4d2_multislots_staging"
$DownloadsDir = Join-Path $RootDir "_downloads"

function Find-L4D2Path {
    $steamPaths = New-Object System.Collections.Generic.List[string]

    $regSteam = (Get-ItemProperty -Path "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath
    if ($regSteam) {
        $steamPaths.Add(($regSteam -replace '/', '\'))
    }

    foreach ($p in @(
        "${env:ProgramFiles(x86)}\Steam",
        "$env:ProgramFiles\Steam",
        "C:\Steam",
        "D:\Steam",
        "E:\Steam"
    )) {
        if ($p -and -not $steamPaths.Contains($p)) {
            $steamPaths.Add($p)
        }
    }

    foreach ($steam in $steamPaths) {
        $direct = Join-Path $steam "steamapps\common\Left 4 Dead 2\left4dead2"
        if (Test-Path $direct) { return $direct }

        $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
        if (Test-Path $vdf) {
            $content = Get-Content $vdf -Raw
            $matches = [regex]::Matches($content, '"path"\s+"([^"]+)"')
            foreach ($m in $matches) {
                $lib = $m.Groups[1].Value -replace '\\\\', '\'
                $candidate = Join-Path $lib "steamapps\common\Left 4 Dead 2\left4dead2"
                if (Test-Path $candidate) { return $candidate }
            }
        }
    }
    return $null
}

function Expand-ZipSelectedEntries {
    param(
        [string]$ZipPath,
        [string]$DestinationDir,
        [string[]]$FileNames
    )
    New-Item -ItemType Directory -Force -Path $DestinationDir | Out-Null
    $zip = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        foreach ($entry in $zip.Entries) {
            if ([string]::IsNullOrEmpty($entry.Name)) { continue }
            if ($FileNames -contains $entry.Name) {
                $targetPath = Join-Path $DestinationDir $entry.Name
                [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $targetPath, $true)
            }
        }
    }
    finally {
        $zip.Dispose()
    }
}

function Expand-ZipSubpathsToSourceMod {
    param(
        [string]$ZipPath,
        [string]$SourceModDir,
        [string[]]$Subpaths
    )
    $zip = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        foreach ($subpath in $Subpaths) {
            $normPrefix = ($subpath.TrimEnd('/') + '/')
            $leafFolder = ($subpath.TrimEnd('/') -split '/')[-1]
            $matched = $false

            foreach ($entry in $zip.Entries) {
                if ($entry.FullName.StartsWith($normPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $matched = $true
                    if ([string]::IsNullOrEmpty($entry.Name)) { continue }
                    $relPath = $entry.FullName.Substring($normPrefix.Length) -replace '/', '\'
                    $targetPath = Join-Path (Join-Path $SourceModDir $leafFolder) $relPath
                    $parentDir = Split-Path -Parent $targetPath
                    New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $targetPath, $true)
                }
            }

            if (-not $matched) {
                throw "Subcaminho esperado nao encontrado no arquivo ZIP: $subpath"
            }
        }
    }
    finally {
        $zip.Dispose()
    }
}

function Expand-ZipSubpathsToRoot {
    param(
        [string]$ZipPath,
        [string]$DestinationRoot,
        [string[]]$Subpaths
    )
    $zip = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        foreach ($subpath in $Subpaths) {
            $normPrefix = ($subpath.TrimEnd('/') + '/')
            $matched = $false

            foreach ($entry in $zip.Entries) {
                if ($entry.FullName.StartsWith($normPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $matched = $true
                    if ([string]::IsNullOrEmpty($entry.Name)) { continue }
                    $relPath = $entry.FullName -replace '/', '\'
                    $targetPath = Join-Path $DestinationRoot $relPath
                    $parentDir = Split-Path -Parent $targetPath
                    New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $targetPath, $true)
                }
            }

            if (-not $matched) {
                throw "Subcaminho esperado nao encontrado no arquivo ZIP: $subpath"
            }
        }
    }
    finally {
        $zip.Dispose()
    }
}

# 1. Localizar pasta do Left 4 Dead 2
if (-not $SkipL4D2Check) {
    $l4d2Dir = if ($L4D2Path) { $L4D2Path } else { Find-L4D2Path }
    if (-not $l4d2Dir) {
        $l4d2Dir = Read-Host "Pasta do L4D2 nao encontrada automaticamente. Cole o caminho da pasta 'left4dead2'"
    }
    $l4d2Dir = $l4d2Dir.Trim().Trim('"')
    if (-not (Test-Path $l4d2Dir)) {
        throw "Pasta invalida: $l4d2Dir"
    }

    $exeCheck = Join-Path (Split-Path -Parent $l4d2Dir) "left4dead2.exe"
    if (-not (Test-Path $exeCheck)) {
        Write-Warning "left4dead2.exe nao encontrado em $(Split-Path -Parent $l4d2Dir). Verifique se apontou para a subpasta 'left4dead2'."
    }

    Write-Host "[OK] Left 4 Dead 2 encontrado em: $l4d2Dir" -ForegroundColor Green
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText((Join-Path $RootDir "l4d2_path.txt"), $l4d2Dir, $utf8NoBom)
}
else {
    Write-Host "[INFO] Modo -SkipL4D2Check ativo: montando apenas o staging para validacao." -ForegroundColor Yellow
}

# 2. Preparar staging limpo e pasta de downloads
if (Test-Path $StagingDir) {
    Remove-Item -Path $StagingDir -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $StagingDir | Out-Null
New-Item -ItemType Directory -Force -Path $DownloadsDir | Out-Null

# 3. Ler manifest, baixar e validar SHA-256 rigorosamente
if (-not (Test-Path $ManifestPath)) {
    throw "manifest.json nao encontrado em: $ManifestPath"
}
$manifest = Get-Content $ManifestPath -Raw | ConvertFrom-Json

foreach ($comp in $manifest.components) {
    Write-Host "-> Processando $($comp.name) ($($comp.version))..." -ForegroundColor Yellow

    if (-not $comp.sha256 -or $comp.sha256 -match 'PREENCHER' -or $comp.sha256.Length -ne 64) {
        throw "SHA-256 ausente ou invalido no manifest.json para '$($comp.name)'. Abortando por seguranca (ADR D-014)."
    }

    $ext = if ($comp.archive_type) { $comp.archive_type } else { "zip" }
    $downloadFile = Join-Path $DownloadsDir "$($comp.name).$ext"
    $needsDownload = $true
    if (Test-Path $downloadFile) {
        $existingHash = (Get-FileHash -Path $downloadFile -Algorithm SHA256).Hash
        if ($existingHash -eq $comp.sha256.ToUpper()) {
            Write-Host "   [OK] Cache local ja validado por SHA-256." -ForegroundColor Green
            $needsDownload = $false
        }
    }

    if ($needsDownload) {
        Invoke-WebRequest -Uri $comp.url -OutFile $downloadFile -UseBasicParsing
        $hash = (Get-FileHash -Path $downloadFile -Algorithm SHA256).Hash
        if ($hash -ne $comp.sha256.ToUpper()) {
            Remove-Item -Path $downloadFile -Force -ErrorAction SilentlyContinue
            throw "Falha de integridade SHA-256 em $($comp.name)! Esperado: $($comp.sha256) | Obtido: $hash"
        }
        Write-Host "   [OK] SHA-256 validado: $hash" -ForegroundColor Green
    }

    $mode = if ($comp.extract_mode) { $comp.extract_mode } else { "root" }
    switch ($mode) {
        "root" {
            Expand-Archive -Path $downloadFile -DestinationPath $StagingDir -Force
        }
        "files_to_addons" {
            $addonsDir = Join-Path $StagingDir "addons"
            Expand-ZipSelectedEntries -ZipPath $downloadFile -DestinationDir $addonsDir -FileNames $comp.files
        }
        "files_to_sourcemod_plugins" {
            $smPluginsDir = Join-Path $StagingDir "addons\sourcemod\plugins"
            Expand-ZipSelectedEntries -ZipPath $downloadFile -DestinationDir $smPluginsDir -FileNames $comp.files
        }
        "subpaths_to_sourcemod" {
            $smDir = Join-Path $StagingDir "addons\sourcemod"
            Expand-ZipSubpathsToSourceMod -ZipPath $downloadFile -SourceModDir $smDir -Subpaths $comp.subpaths
        }
        "subpaths_to_root" {
            Expand-ZipSubpathsToRoot -ZipPath $downloadFile -DestinationRoot $StagingDir -Subpaths $comp.subpaths
        }
        "copy_file_to_sourcemod_gamedata" {
            $gdDir = Join-Path $StagingDir "addons\sourcemod\gamedata"
            New-Item -ItemType Directory -Force -Path $gdDir | Out-Null
            $outName = if ($comp.output_name) { $comp.output_name } else { "$($comp.name).txt" }
            Copy-Item -Path $downloadFile -Destination (Join-Path $gdDir $outName) -Force
        }
        "copy_file_to_sourcemod_include" {
            $incDir = Join-Path $StagingDir "addons\sourcemod\scripting\include"
            New-Item -ItemType Directory -Force -Path $incDir | Out-Null
            $outName = if ($comp.output_name) { $comp.output_name } else { "$($comp.name).inc" }
            Copy-Item -Path $downloadFile -Destination (Join-Path $incDir $outName) -Force
        }
        "extract_nupkg_dll_to_downloads" {
            $outName = if ($comp.output_name) { $comp.output_name } else { "$($comp.name).dll" }
            $dllOutPath = Join-Path $DownloadsDir $outName
            $zip = [System.IO.Compression.ZipFile]::OpenRead($downloadFile)
            try {
                $dllEntry = $zip.Entries | Where-Object { $_.FullName -ieq $comp.entry_path } | Select-Object -First 1
                if (-not $dllEntry) {
                    throw "Entrada '$($comp.entry_path)' nao encontrada no pacote $($comp.name)."
                }
                [System.IO.Compression.ZipFileExtensions]::ExtractToFile($dllEntry, $dllOutPath, $true)
            }
            finally {
                $zip.Dispose()
            }
        }
        "compile_sp_to_sourcemod_plugins" {
            $scriptingDir = Join-Path $StagingDir "addons\sourcemod\scripting"
            $includeDir = Join-Path $scriptingDir "include"
            $smPluginsDir = Join-Path $StagingDir "addons\sourcemod\plugins"
            $spcomp = Join-Path $scriptingDir "spcomp.exe"
            if (-not (Test-Path $spcomp)) { $spcomp = Join-Path $scriptingDir "spcomp64.exe" }
            if (-not (Test-Path $spcomp)) {
                throw "Compilador SourcePawn (spcomp.exe) nao encontrado em $scriptingDir. Verifique se sourcemod vem antes no manifest.json."
            }
            $outName = if ($comp.output_name) { $comp.output_name } else { "$($comp.name).smx" }
            $outPath = Join-Path $smPluginsDir $outName
            Write-Host "   -> Compilando $($comp.name).sp com spcomp..." -ForegroundColor Cyan
            $compileOut = & $spcomp $downloadFile "-i$includeDir" "-o$outPath" 2>&1
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outPath)) {
                throw "Falha ao compilar $($comp.name).sp:`n$($compileOut -join "`n")"
            }
            Write-Host "   [OK] Compilado com sucesso: $outName" -ForegroundColor Green
        }
        default {
            throw "Modo de extracao desconhecido '$mode' para $($comp.name)."
        }
    }
}

# 4. Preparar assets dos Emotes Fortnite 100% nativamente em PowerShell (sem exigir Python)
$emotesBuilder = Join-Path $RootDir "tools\build_emotes_assets.ps1"
$sharpZipDll = Join-Path $DownloadsDir "ICSharpCode.SharpZipLib.dll"
Write-Host "-> Preparando audios, patches e VPK da Roda de Emotes Fortnite (PowerShell nativo)..." -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $emotesBuilder -RootDir $RootDir -StagingDir $StagingDir -SharpZipLibDll $sharpZipDll
if ($LASTEXITCODE -ne 0) {
    throw "Falha ao preparar assets/VPK do Fortnite Emotes Extended."
}

$scriptingDir = Join-Path $StagingDir "addons\sourcemod\scripting"
$includeDir = Join-Path $scriptingDir "include"
$smPluginsDir = Join-Path $StagingDir "addons\sourcemod\plugins"
$spcomp = Join-Path $scriptingDir "spcomp.exe"
if (-not (Test-Path $spcomp)) { $spcomp = Join-Path $scriptingDir "spcomp64.exe" }
if (-not (Test-Path $spcomp)) {
    throw "Compilador SourcePawn (spcomp.exe) nao encontrado em $scriptingDir."
}
$fnEmotesSp = Join-Path $scriptingDir "fortnite_emotes_extended.sp"
$fnEmotesSmx = Join-Path $smPluginsDir "fortnite_emotes_extended.smx"
Write-Host "-> Recompilando fortnite_emotes_extended.sp (com suporte a roda radial e correcoes)..." -ForegroundColor Cyan
$compileFnOut = & $spcomp $fnEmotesSp "-i$includeDir" "-i$scriptingDir" "-o$fnEmotesSmx" 2>&1
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $fnEmotesSmx)) {
    throw "Falha ao compilar fortnite_emotes_extended.sp:`n$($compileFnOut -join "`n")"
}
Write-Host "   [OK] fortnite_emotes_extended.smx compilado com sucesso!" -ForegroundColor Green

$chatTpSp = Join-Path $RootDir "plugins_src\l4d2_chat_teleport.sp"
$chatTpSmx = Join-Path $smPluginsDir "l4d2_chat_teleport.smx"
if (-not (Test-Path $chatTpSp)) {
    throw "Codigo-fonte do plugin de teleporte nao encontrado em: $chatTpSp"
}
Write-Host "-> Compilando l4d2_chat_teleport.sp (/tp, /tphere, /tpall, /stuck)..." -ForegroundColor Cyan
$compileTpOut = & $spcomp $chatTpSp "-i$includeDir" "-o$chatTpSmx" 2>&1
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $chatTpSmx)) {
    throw "Falha ao compilar l4d2_chat_teleport.sp:`n$($compileTpOut -join "`n")"
}
Write-Host "   [OK] l4d2_chat_teleport.smx compilado com sucesso!" -ForegroundColor Green

$hostFunSp = Join-Path $RootDir "plugins_src\l4d2_host_admin_fun.sp"
$hostFunSmx = Join-Path $smPluginsDir "l4d2_host_admin_fun.smx"
if (-not (Test-Path $hostFunSp)) {
    throw "Codigo-fonte do plugin de admin/diversao nao encontrado em: $hostFunSp"
}
Write-Host "-> Compilando l4d2_host_admin_fun.sp (Auto-Admin Host + /fun)..." -ForegroundColor Cyan
$compileFunOut = & $spcomp $hostFunSp "-i$includeDir" "-o$hostFunSmx" 2>&1
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $hostFunSmx)) {
    throw "Falha ao compilar l4d2_host_admin_fun.sp:`n$($compileFunOut -join "`n")"
}
Write-Host "   [OK] l4d2_host_admin_fun.smx compilado com sucesso!" -ForegroundColor Green

foreach ($customPlg in @(
    @{ Sp = "plugins_src\l4d2_coop_mvp.sp"; Smx = "l4d2_coop_mvp.smx"; Desc = "Boss HP HUD + Placar MVP (/mvp)" },
    @{ Sp = "plugins_src\l4d2_incap_crawl.sp"; Smx = "l4d2_incap_crawl.smx"; Desc = "Rastejar Caido + Transferencia de Itens (/passar)" }
)) {
    $srcPath = Join-Path $RootDir $customPlg.Sp
    $outPath = Join-Path $smPluginsDir $customPlg.Smx
    if (-not (Test-Path $srcPath)) {
        throw "Codigo-fonte nao encontrado: $srcPath"
    }
    Write-Host "-> Compilando $($customPlg.Sp) ($($customPlg.Desc))..." -ForegroundColor Cyan
    $cOut = & $spcomp $srcPath "-i$includeDir" "-o$outPath" 2>&1
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outPath)) {
        throw "Falha ao compilar $($customPlg.Sp):`n$($cOut -join "`n")"
    }
    Write-Host "   [OK] $($customPlg.Smx) compilado com sucesso!" -ForegroundColor Green
}

# Corrigir ABI Windows (__thiscall RET 4) no gamedata do l4d2_inputkill_block:
# CBaseEntity::InputKill(inputdata_t &) recebe referencia (ponteiro 4 bytes = objectptr), nao struct por valor (20 bytes).
$ikGamedata = Join-Path $StagingDir "addons\sourcemod\gamedata\l4d2_inputkill_block.txt"
if (Test-Path $ikGamedata) {
    $ikTxt = [System.IO.File]::ReadAllText($ikGamedata)
    $ikFixed = [regex]::Replace($ikTxt, '"type"\s+"object"\s*\r?\n\s*"size"\s+"20"', '"type"  "objectptr"')
    if ($ikFixed -ne $ikTxt) {
        $utf8NoBomGd = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($ikGamedata, $ikFixed, $utf8NoBomGd)
        Write-Host "   [OK] l4d2_inputkill_block.txt corrigido para ABI Windows (objectptr / RET 4)." -ForegroundColor Green
    }
}

# 5. Remover plugin padrao incompativel com L4D2 (nextmap.smx) e copiar configs e traducoes PT-BR
$nextmapPlugin = Join-Path $StagingDir "addons\sourcemod\plugins\nextmap.smx"
if (Test-Path $nextmapPlugin) {
    Remove-Item -Path $nextmapPlugin -Force -ErrorAction SilentlyContinue
}

$cfgTarget = Join-Path $StagingDir "cfg"
$smCfgTarget = Join-Path $StagingDir "cfg\sourcemod"
$smTransTarget = Join-Path $StagingDir "addons\sourcemod\translations"
New-Item -ItemType Directory -Force -Path $cfgTarget | Out-Null
New-Item -ItemType Directory -Force -Path $smCfgTarget | Out-Null
New-Item -ItemType Directory -Force -Path $smTransTarget | Out-Null

Copy-Item (Join-Path $RootDir "configs\listenserver.cfg") -Destination (Join-Path $cfgTarget "listenserver.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\emotes_wheel.cfg") -Destination (Join-Path $cfgTarget "emotes_wheel.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\sourcemod.cfg") -Destination (Join-Path $smCfgTarget "sourcemod.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\l4dmultislots.cfg") -Destination (Join-Path $smCfgTarget "l4dmultislots.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\l4d2_unique_survivors.cfg") -Destination (Join-Path $smCfgTarget "l4d2_unique_survivors.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\l4dscs.cfg") -Destination (Join-Path $smCfgTarget "l4dscs.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\fortnite_emotes_extended.cfg") -Destination (Join-Path $smCfgTarget "fortnite_emotes_extended.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\l4d2_chat_teleport.cfg") -Destination (Join-Path $smCfgTarget "l4d2_chat_teleport.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\l4d2_host_admin_fun.cfg") -Destination (Join-Path $smCfgTarget "l4d2_host_admin_fun.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\l4d2_coop_mvp.cfg") -Destination (Join-Path $smCfgTarget "l4d2_coop_mvp.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\l4d2_incap_crawl.cfg") -Destination (Join-Path $smCfgTarget "l4d2_incap_crawl.cfg") -Force
Copy-Item (Join-Path $RootDir "configs\translations\fnemotes.phrases.txt") -Destination (Join-Path $smTransTarget "fnemotes.phrases.txt") -Force
Copy-Item (Join-Path $RootDir "configs\translations\fnemotes_original.phrases.txt") -Destination (Join-Path $smTransTarget "fnemotes_original.phrases.txt") -Force

# 6. Validar presenca dos artefatos essenciais no staging
$requiredFiles = @(
    "addons\metamod.vdf",
    "addons\metamod\bin\server.dll",
    "addons\metamod\sourcemod.vdf",
    "addons\l4dtoolz.dll",
    "addons\l4dtoolz.vdf",
    "addons\l4d2_fortnite_emotes_wheel.vpk",
    "addons\sourcemod\extensions\dhooks.ext.dll",
    "addons\sourcemod\plugins\left4dhooks.smx",
    "addons\sourcemod\gamedata\left4dhooks.l4d2.txt",
    "addons\sourcemod\plugins\l4d_CreateSurvivorBot.smx",
    "addons\sourcemod\gamedata\l4d_CreateSurvivorBot.txt",
    "addons\sourcemod\plugins\l4dmultislots.smx",
    "addons\sourcemod\translations\l4dmultislots.phrases.txt",
    "addons\sourcemod\plugins\l4d2_vocalizebasedmodel.smx",
    "addons\sourcemod\gamedata\l4d2_vocalizebasedmodel.txt",
    "addons\sourcemod\plugins\l4d2_trigger_flow_fix.smx",
    "addons\sourcemod\plugins\l4dafkfix_deadbot.smx",
    "addons\sourcemod\gamedata\l4d_both_fixUpgradePack.txt",
    "addons\sourcemod\plugins\l4d_both_fixUpgradePack.smx",
    "addons\sourcemod\gamedata\l4d2_rescue_vehicle_multi.txt",
    "addons\sourcemod\plugins\l4d2_rescue_vehicle_multi.smx",
    "addons\sourcemod\plugins\hp_tank_show.smx",
    "addons\sourcemod\plugins\l4d2_unique_survivors.smx",
    "addons\sourcemod\plugins\survivor_chat_select.smx",
    "addons\sourcemod\gamedata\survivor_afk_fix.txt",
    "addons\sourcemod\plugins\survivor_afk_fix.smx",
    "addons\sourcemod\gamedata\l4d2_inputkill_block.txt",
    "addons\sourcemod\plugins\l4d2_inputkill_block.smx",
    "addons\sourcemod\plugins\l4d2_chat_teleport.smx",
    "addons\sourcemod\plugins\l4d2_host_admin_fun.smx",
    "addons\sourcemod\plugins\l4d2_coop_mvp.smx",
    "addons\sourcemod\plugins\l4d2_incap_crawl.smx",
    "addons\sourcemod\plugins\fortnite_emotes_extended.smx",
    "addons\sourcemod\data\fnemotes\fnemotes_original.cfg",
    "addons\sourcemod\translations\fnemotes.phrases.txt",
    "addons\sourcemod\translations\fnemotes_original.phrases.txt",
    "models\fortnite_emotes\original\fnemotesv101.mdl",
    "models\fortnite_emotes\original\fnemotesv101.vvd",
    "models\fortnite_emotes\original\fnemotesv101.dx90.vtx",
    "sound\fortnite_emotes\original\Athena_Emote_Floss.mp3",
    "sound\fortnite_emotes\original\Athena_Emotes_Takethel.mp3",
    "cfg\listenserver.cfg",
    "cfg\emotes_wheel.cfg",
    "cfg\sourcemod\sourcemod.cfg",
    "cfg\sourcemod\l4dmultislots.cfg",
    "cfg\sourcemod\l4d2_unique_survivors.cfg",
    "cfg\sourcemod\l4dscs.cfg",
    "cfg\sourcemod\fortnite_emotes_extended.cfg",
    "cfg\sourcemod\l4d2_chat_teleport.cfg",
    "cfg\sourcemod\l4d2_host_admin_fun.cfg",
    "cfg\sourcemod\l4d2_coop_mvp.cfg",
    "cfg\sourcemod\l4d2_incap_crawl.cfg"
)

foreach ($rel in $requiredFiles) {
    $full = Join-Path $StagingDir $rel
    if (-not (Test-Path $full)) {
        throw "Arquivo obrigatorio ausente no staging apos extracao: $rel"
    }
}

if (-not $KeepDownloads) {
    Remove-Item -Path $DownloadsDir -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "`n=== Setup concluido com sucesso! ===" -ForegroundColor Green
Write-Host "Todos os $($manifest.components.Count) pacotes oficiais foram verificados (SHA-256) e montados em: $StagingDir" -ForegroundColor Green
Write-Host "Agora execute 'Jogar_L4D2_Multislots.bat' para iniciar o jogo em modo Host (8 slots, seguro para VAC)."
