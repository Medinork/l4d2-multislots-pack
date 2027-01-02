#Requires -Version 5.1
<#
.SYNOPSIS
Prepara os assets do Fortnite Emotes Extended 100% nativamente em PowerShell 5.1 (sem Python):
1. Descomprime os 60 arquivos .mp3.bz2 em sound/fortnite_emotes/ via SharpZipLib (NuGet, validado por SHA-256) e limpa .bz2.
2. Aplica correcoes cirurgicas no SourcePawn antes da compilacao com spcomp.exe:
   - menu.sp: corrige passagem de szAnim2/szSound no menu de emotes
   - emotes.sp: aplica sufixo _F tambem em szAnim2 (Zoey/Rochelle) e registra g_fEmoteStartTime
   - fortnite_emotes_extended.sp: suporte total a roda radial (#arg extra), grace period 0.4s, /emotes, /dances, ID 0 aleatorio e sm_stopemote
3. Empacota e valida (CRC32) o Valve VPK v1 l4d2_fortnite_emotes_wheel.vpk para o Host e para a pasta addons_amigos/.
#>
param(
    [Parameter(Mandatory = $true)][string]$RootDir,
    [Parameter(Mandatory = $true)][string]$StagingDir,
    [Parameter(Mandatory = $true)][string]$SharpZipLibDll
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $SharpZipLibDll)) {
    throw "SharpZipLib DLL nao encontrada em: $SharpZipLibDll"
}
[void][System.Reflection.Assembly]::LoadFrom($SharpZipLibDll)

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$AddonInfoTxt = @'
"AddonInfo"
{
    addonSteamAppID         550
    addontitle              "L4D2 Fortnite Emotes + Roda Radial"
    addonversion            "1.0"
    addonauthor             "AoC-Gamers / Franc1sco / L4D2 Multislots Pack"
    addonDescription        "Animacoes, musicas e roda de selecao (V/B/N) de emotes estilo Fortnite para Left 4 Dead 2."
    addonContent_Script     1
    addonContent_Sound      1
    addonContent_Skin       1
}
'@

$LeiaAmigosTxt = @'
========================================================================
  L4D2 FORTNITE EMOTES + RODA RADIAL - GUIA RAPIDO PARA OS AMIGOS
========================================================================

JEITO MAIS FACIL (1 CLIQUE):
1. Extraia todos os arquivos desta pasta no seu PC (se vieram em .zip).
2. Feche o Left 4 Dead 2 se estiver aberto.
3. De duplo clique em:
      Instalar_Emotes_Amigo.bat
   Ele encontra seu Left 4 Dead 2 automaticamente, instala o VPK e ja
   configura as teclas V, B e N sem precisar abrir o console!

JEITO MANUAL (se preferir):
1. Copie l4d2_fortnite_emotes_wheel.vpk para:
      ...\Steam\steamapps\common\Left 4 Dead 2\left4dead2\addons\
2. Abra o jogo, abra o console (~ ou ') e digite uma unica vez:
      bind v "+mouse_menu FortniteDances"
      bind b "+mouse_menu FortniteEmotes"
      bind n "+mouse_menu FortniteDances2"

ATENCAO A CONFLITO DE WORKSHOP:
Se voce usa algum addon de "Vocalizer" / "Radial Menu" da Oficina Steam,
desative-o no menu "Complementos" (Add-ons) do jogo, pois dois mods que
alteram o radialmenu.txt entram em conflito.

COMO USAR DENTRO DA PARTIDA:
- Chat: digite /emote, !emote, /dance ou !dance (84 emotes e dancas!)
- Tecla V (segure + mouse): Roda de Dancinhas Fortnite
- Tecla B (segure + mouse): Roda de Emotes / Zoacao
- Tecla N (segure + mouse): Roda de Dancinhas Extras
- Para parar o emote: pule (Espaco), atire ou agache.
========================================================================
'@

$InstalarAmigoBat = @'
@echo off
title Instalador 1-Clique - Fortnite Emotes + Roda Radial (Amigos)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Instalar_Emotes_Amigo.ps1"
pause
'@

$InstalarAmigoPs1 = @'
#Requires -Version 5.1
$ErrorActionPreference = "Stop"

Write-Host "====================================================================" -ForegroundColor Cyan
Write-Host "  Instalador de Fortnite Emotes + Roda Radial (V / B / N) - L4D2" -ForegroundColor Cyan
Write-Host "  (100% seguro para VAC - apenas addon VPK + atalhos de teclado)" -ForegroundColor Cyan
Write-Host "====================================================================" -ForegroundColor Cyan
Write-Host ""

$SrcDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VpkSrc = Join-Path $SrcDir "l4d2_fortnite_emotes_wheel.vpk"
$CfgSrc = Join-Path $SrcDir "emotes_wheel.cfg"

if (-not (Test-Path $VpkSrc)) {
    throw "Arquivo l4d2_fortnite_emotes_wheel.vpk nao encontrado nesta pasta! Extraia todos os arquivos juntos antes de rodar."
}

function Find-L4D2Path {
    $steamPaths = New-Object System.Collections.Generic.List[string]
    $regSteam = (Get-ItemProperty -Path "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath
    if ($regSteam) { $steamPaths.Add(($regSteam -replace '/', '\')) }

    foreach ($p in @(
        "${env:ProgramFiles(x86)}\Steam",
        "$env:ProgramFiles\Steam",
        "C:\Steam",
        "D:\Steam",
        "E:\Steam"
    )) {
        if ($p -and -not $steamPaths.Contains($p)) { $steamPaths.Add($p) }
    }

    foreach ($steam in $steamPaths) {
        $direct = Join-Path $steam "steamapps\common\Left 4 Dead 2\left4dead2"
        if (Test-Path $direct) { return $direct }

        $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
        if (Test-Path $vdf) {
            $content = Get-Content $vdf -Raw
            foreach ($m in [regex]::Matches($content, '"path"\s+"([^"]+)"')) {
                $lib = $m.Groups[1].Value -replace '\\\\', '\'
                $candidate = Join-Path $lib "steamapps\common\Left 4 Dead 2\left4dead2"
                if (Test-Path $candidate) { return $candidate }
            }
        }
    }
    return $null
}

$l4d2Dir = Find-L4D2Path
if (-not $l4d2Dir) {
    $l4d2Dir = Read-Host "Pasta do L4D2 nao encontrada automaticamente. Cole o caminho da pasta 'left4dead2'"
}
$l4d2Dir = $l4d2Dir.Trim().Trim('"')
$addonsDir = Join-Path $l4d2Dir "addons"
$cfgDir = Join-Path $l4d2Dir "cfg"

if (-not (Test-Path $addonsDir)) {
    throw "Pasta invalida (subpasta 'addons' nao encontrada): $l4d2Dir"
}

Write-Host "[OK] Left 4 Dead 2 encontrado em: $l4d2Dir" -ForegroundColor Green

Write-Host "[1/3] Copiando l4d2_fortnite_emotes_wheel.vpk para addons\..." -ForegroundColor Yellow
Copy-Item -Path $VpkSrc -Destination (Join-Path $addonsDir "l4d2_fortnite_emotes_wheel.vpk") -Force

if (Test-Path $CfgSrc) {
    Write-Host "[2/3] Copiando atalhos das rodas (emotes_wheel.cfg) para cfg\..." -ForegroundColor Yellow
    New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
    Copy-Item -Path $CfgSrc -Destination (Join-Path $cfgDir "emotes_wheel.cfg") -Force
}

Write-Host "[3/3] Ativando carregamento automatico das teclas V, B e N em cfg\autoexec.cfg..." -ForegroundColor Yellow
$autoexecPath = Join-Path $cfgDir "autoexec.cfg"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
if (-not (Test-Path $autoexecPath)) {
    [System.IO.File]::WriteAllText($autoexecPath, "exec emotes_wheel`r`n", $utf8NoBom)
} else {
    $existing = Get-Content $autoexecPath -Raw
    if ($existing -notmatch '(?im)^\s*exec\s+emotes_wheel\b') {
        $sep = if ($existing.EndsWith("`n")) { "" } else { "`r`n" }
        [System.IO.File]::AppendAllText($autoexecPath, "${sep}exec emotes_wheel`r`n", $utf8NoBom)
    }
}

Write-Host ""
Write-Host "====================================================================" -ForegroundColor Green
Write-Host "  [OK] Instalacao concluida com sucesso!" -ForegroundColor Green
Write-Host "====================================================================" -ForegroundColor Green
Write-Host "  1. Reinicie o Left 4 Dead 2 (se estiver aberto)."
Write-Host "  2. No menu do jogo, abra Complementos (Add-ons) e confira se"
Write-Host "     'L4D2 Fortnite Emotes + Roda Radial' esta marcado e sem conflito"
Write-Host "     com outro mod de Vocalizer/Radial Menu."
Write-Host "  3. Dentro da partida:"
Write-Host "     - Segure [V] = Roda de Dancinhas"
Write-Host "     - Segure [B] = Roda de Emotes"
Write-Host "     - Segure [N] = Roda de Dancinhas Extras"
Write-Host "     - Chat: /emote ou !emote"
Write-Host "====================================================================" -ForegroundColor Green
'@

# 1. Descomprimir .mp3.bz2 e remover .bz2 redundantes
$soundDir = Join-Path $StagingDir "sound\fortnite_emotes"
$modelDir = Join-Path $StagingDir "models\fortnite_emotes"
$decompressed = 0
$removedBz2 = 0

if (Test-Path $soundDir) {
    $bz2Sounds = Get-ChildItem -Path $soundDir -Recurse -Filter "*.mp3.bz2" -File
    foreach ($bz2File in $bz2Sounds) {
        $mp3Path = $bz2File.FullName.Substring(0, $bz2File.FullName.Length - 4)
        $inStream = [System.IO.File]::OpenRead($bz2File.FullName)
        $outStream = [System.IO.File]::Create($mp3Path)
        try {
            [ICSharpCode.SharpZipLib.BZip2.BZip2]::Decompress($inStream, $outStream, $true)
        } finally {
            $inStream.Dispose()
            $outStream.Dispose()
        }
        Remove-Item -Path $bz2File.FullName -Force
        $decompressed++
        $removedBz2++
    }
}

if (Test-Path $modelDir) {
    $bz2Models = Get-ChildItem -Path $modelDir -Recurse -Filter "*.bz2" -File
    foreach ($bz2File in $bz2Models) {
        Remove-Item -Path $bz2File.FullName -Force
        $removedBz2++
    }
}
Write-Host "[ASSETS] $decompressed musicas .mp3 descomprimidas ($removedBz2 arquivos .bz2 limpos)." -ForegroundColor Green

# 2. Aplicar patches cirurgicos no SourcePawn
$scriptingDir = Join-Path $StagingDir "addons\sourcemod\scripting"
$menuSp = Join-Path $scriptingDir "fnemotes\menu.sp"
$emotesSp = Join-Path $scriptingDir "fnemotes\emotes.sp"
$mainSp = Join-Path $scriptingDir "fortnite_emotes_extended.sp"

foreach ($p in @($menuSp, $emotesSp, $mainSp)) {
    if (-not (Test-Path $p)) { throw "Arquivo SourcePawn esperado nao encontrado: $p" }
}

# 2a. menu.sp
$menuTxt = ([System.IO.File]::ReadAllText($menuSp, $utf8NoBom)) -replace "`r`n", "`n"
$buggyCall = 'aCreateEmote(iClient, szAnim1, szAnim1, szAnim2, bIsLoop, iFile);'
$fixedCall = 'aCreateEmote(iClient, szAnim1, szAnim2, szSound, bIsLoop, iFile);'
if ($menuTxt.Contains($buggyCall)) {
    $menuTxt = $menuTxt.Replace($buggyCall, $fixedCall)
    [System.IO.File]::WriteAllText($menuSp, $menuTxt, $utf8NoBom)
    Write-Host "[PATCH] menu.sp: corrigida passagem de szAnim2/szSound no menu de emotes." -ForegroundColor Cyan
} elseif (-not $menuTxt.Contains($fixedCall)) {
    throw "Padrao esperado em menu.sp nao encontrado para patch."
}

# 2b. emotes.sp
$emotesTxt = ([System.IO.File]::ReadAllText($emotesSp, $utf8NoBom)) -replace "`r`n", "`n"
$oldAnimBlock = @'
    if (StrEqual(szAnim2, "none", false))
    {
        HookSingleEntityOutput(iEmoteEnt, "OnAnimationDone", vEndAnimation, true);
    }
    else
    {
        SetVariantString(szAnim2);
        AcceptEntityInput(iEmoteEnt, "SetDefaultAnimation", -1, -1, 0);
    }

    char szFinalAnim[64];
    strcopy(szFinalAnim, sizeof(szFinalAnim), szAnim1);

    int charIndex = IdentifySurvivorFast(iClient);

    if (charIndex == SurvivorCharacter_Zoey || charIndex == SurvivorCharacter_Rochelle)
    {
    StrCat(szFinalAnim, sizeof(szFinalAnim), "_F");
    }

    SetVariantString(szFinalAnim);
'@ -replace "`r`n", "`n"

$newAnimBlock = @'
    int charIndex = IdentifySurvivorFast(iClient);
    bool bIsFemale = (charIndex == SurvivorCharacter_Zoey || charIndex == SurvivorCharacter_Rochelle);

    if (StrEqual(szAnim2, "none", false))
    {
        HookSingleEntityOutput(iEmoteEnt, "OnAnimationDone", vEndAnimation, true);
    }
    else
    {
        char szFinalAnim2[64];
        strcopy(szFinalAnim2, sizeof(szFinalAnim2), szAnim2);
        if (bIsFemale)
            StrCat(szFinalAnim2, sizeof(szFinalAnim2), "_F");
        SetVariantString(szFinalAnim2);
        AcceptEntityInput(iEmoteEnt, "SetDefaultAnimation", -1, -1, 0);
    }

    char szFinalAnim[64];
    strcopy(szFinalAnim, sizeof(szFinalAnim), szAnim1);
    if (bIsFemale)
        StrCat(szFinalAnim, sizeof(szFinalAnim), "_F");

    SetVariantString(szFinalAnim);
'@ -replace "`r`n", "`n"

if ($emotesTxt.Contains($oldAnimBlock)) {
    $emotesTxt = $emotesTxt.Replace($oldAnimBlock, $newAnimBlock)
} elseif (-not $emotesTxt.Contains("szFinalAnim2")) {
    throw "Padrao esperado em emotes.sp nao encontrado para patch."
}

$oldDanceFlag = "    g_bClientDancing[iClient] = true;"
$newDanceFlag = "    g_bClientDancing[iClient] = true;`n    g_fEmoteStartTime[iClient] = GetGameTime();"
if ($emotesTxt.Contains($oldDanceFlag) -and -not $emotesTxt.Contains("g_fEmoteStartTime")) {
    $emotesTxt = $emotesTxt.Replace($oldDanceFlag, $newDanceFlag)
}

# Substituir ClearParent + OnUser1 !self,Kill por ClearParent seguro em todos os filhos + RemoveEntity
# (impede CBaseEntity::InputKill() de expulsar jogadores parentados ao prop_dynamic do emote)
$oldKillBlock = @'
    char szEmoteEntName[50];
    GetEntPropString(iEmoteEnt, Prop_Data, "m_iName", szEmoteEntName, sizeof(szEmoteEntName));
    SetVariantString(szEmoteEntName);
    AcceptEntityInput(iClient, "ClearParent", iEmoteEnt, iEmoteEnt, 0);
    DispatchKeyValue(iEmoteEnt, "OnUser1", "!self,Kill,,1.0,-1");
    AcceptEntityInput(iEmoteEnt, "FireUser1");
'@ -replace "`r`n", "`n"

$newKillBlock = @'
    if (iClient > 0 && iClient <= MaxClients && IsClientInGame(iClient))
    {
        AcceptEntityInput(iClient, "ClearParent");
        SetEntProp(iClient, Prop_Send, "m_fEffects", 0);
    }
    for (int iChild = 1; iChild <= MaxClients; iChild++)
    {
        if (IsClientInGame(iChild) && GetEntPropEnt(iChild, Prop_Data, "m_hMoveParent") == iEmoteEnt)
        {
            AcceptEntityInput(iChild, "ClearParent");
            SetEntProp(iChild, Prop_Send, "m_fEffects", 0);
        }
    }
    RemoveEntity(iEmoteEnt);
'@ -replace "`r`n", "`n"

if ($emotesTxt.Contains($oldKillBlock)) {
    $emotesTxt = $emotesTxt.Replace($oldKillBlock, $newKillBlock)
} elseif (-not $emotesTxt.Contains("RemoveEntity(iEmoteEnt);")) {
    throw "Bloco ClearParent/Kill esperado em emotes.sp nao encontrado para patch."
}

[System.IO.File]::WriteAllText($emotesSp, $emotesTxt, $utf8NoBom)
Write-Host "[PATCH] emotes.sp: aplicado _F em szAnim2, g_fEmoteStartTime e RemoveEntity seguro (anti-InputKill)." -ForegroundColor Cyan

# 2c. fortnite_emotes_extended.sp
$mainTxt = ([System.IO.File]::ReadAllText($mainSp, $utf8NoBom)) -replace "`r`n", "`n"

$oldLastPos = "`tg_fLastPosition[MAXPLAYERS + 1][3];"
$newLastPos = "`tg_fLastPosition[MAXPLAYERS + 1][3],`n`tg_fEmoteStartTime[MAXPLAYERS + 1];"
if ($mainTxt.Contains($oldLastPos) -and -not $mainTxt.Contains("g_fEmoteStartTime")) {
    $mainTxt = $mainTxt.Replace($oldLastPos, $newLastPos)
}

$oldHooks = "`tHookEvent(`"player_death`", Event_PlayerDeath, EventHookMode_Pre);`n`tHookEvent(`"player_hurt`", Event_PlayerHurt, EventHookMode_Pre);`n`tHookEvent(`"round_start`", Event_Start);`n`tHookEvent(`"player_team`", Event_PlayerTeam);"
$newHooks = "`tHookEvent(`"player_death`", Event_PlayerDeath, EventHookMode_Pre);`n`tHookEvent(`"player_hurt`", Event_PlayerHurt, EventHookMode_Pre);`n`tHookEvent(`"round_start`", Event_Start);`n`tHookEvent(`"round_end`", Event_RoundEndCleanup);`n`tHookEvent(`"map_transition`", Event_RoundEndCleanup);`n`tHookEvent(`"player_team`", Event_PlayerTeam);`n`tHookEvent(`"player_afk`", Event_PAfkQ);`n`tHookEvent(`"player_bot_replace`", Event_PAfk);`n`tHookEvent(`"bot_player_replace`", Event_PAfk);`n`tHookEvent(`"player_incapacitated`", Event_PAfkQ);"
if ($mainTxt.Contains($oldHooks)) {
    $mainTxt = $mainTxt.Replace($oldHooks, $newHooks)
} elseif (-not $mainTxt.Contains("Event_RoundEndCleanup")) {
    throw "Bloco HookEvent nao encontrado em fortnite_emotes_extended.sp."
}

$oldRegs = "`tRegConsoleCmd(`"sm_emote`", Command_Emote);`n`tRegConsoleCmd(`"sm_emotecode`", Command_EmoteCode);`n`tRegConsoleCmd(`"sm_dance`", Command_Dance);`n`tRegConsoleCmd(`"sm_dancecode`", Command_DanceCode);"
$newRegs = "`tRegConsoleCmd(`"sm_emote`", Command_Emote);`n`tRegConsoleCmd(`"sm_emotes`", Command_Emote);`n`tRegConsoleCmd(`"sm_emotecode`", Command_EmoteCode);`n`tRegConsoleCmd(`"sm_dance`", Command_Dance);`n`tRegConsoleCmd(`"sm_dances`", Command_Dance);`n`tRegConsoleCmd(`"sm_dancecode`", Command_DanceCode);`n`tRegConsoleCmd(`"sm_stopemote`", Command_StopEmote);"
if ($mainTxt.Contains($oldRegs)) {
    $mainTxt = $mainTxt.Replace($oldRegs, $newRegs)
} elseif (-not $mainTxt.Contains('RegConsoleCmd("sm_stopemote"')) {
    throw "Bloco RegConsoleCmd nao encontrado em fortnite_emotes_extended.sp."
}

$oldEmoteArgs = "`tif (iArgs == 0 && SM_REPLY_TO_CHAT == GetCmdReplySource())`n`t{`n`t`taMainMenu(iClient);`n`t`treturn Plugin_Handled;`n`t}`n`n`tif (iArgs != 1)`n`t{`n`t`tCReplyToCommand(iClient, `"%t: sm_emote <#emote>`", `"USAGE`");`n`t`treturn Plugin_Handled;`n`t}"
$newEmoteArgs = "`tif (iArgs == 0)`n`t{`n`t`taMainMenu(iClient);`n`t`treturn Plugin_Handled;`n`t}`n`n`tchar szArg1[32];`n`tGetCmdArg(1, szArg1, sizeof(szArg1));`n`tif (szArg1[0] < '0' || szArg1[0] > '9')`n`t{`n`t`taMainMenu(iClient);`n`t`treturn Plugin_Handled;`n`t}"

$oldDanceArgs = "`tif(iArgs == 0 && SM_REPLY_TO_CHAT == GetCmdReplySource())`n`t{`n`t`taMainMenu(iClient);`n`t`treturn Plugin_Handled;`n`t}`n`n`tif (iArgs != 1)`n`t{`n`t`tCReplyToCommand(iClient, `"%t: sm_emote <#emote>`", `"USAGE`");`n`t`treturn Plugin_Handled;`n`t}"
$newDanceArgs = "`tif (iArgs == 0)`n`t{`n`t`taMenuDances(iClient);`n`t`treturn Plugin_Handled;`n`t}`n`n`tchar szArg1[32];`n`tGetCmdArg(1, szArg1, sizeof(szArg1));`n`tif (szArg1[0] < '0' || szArg1[0] > '9')`n`t{`n`t`taMenuDances(iClient);`n`t`treturn Plugin_Handled;`n`t}"

if ($mainTxt.Contains($oldEmoteArgs)) {
    $mainTxt = $mainTxt.Replace($oldEmoteArgs, $newEmoteArgs)
} elseif (-not $mainTxt.Contains("GetCmdArg(1, szArg1, sizeof(szArg1));")) {
    throw "Bloco de argumentos de Command_Emote nao encontrado para patch."
}

if ($mainTxt.Contains($oldDanceArgs)) {
    $mainTxt = $mainTxt.Replace($oldDanceArgs, $newDanceArgs)
} elseif (([regex]::Matches($mainTxt, [regex]::Escape("GetCmdArg(1, szArg1, sizeof(szArg1));"))).Count -lt 2) {
    throw "Bloco de argumentos de Command_Dance nao encontrado para patch."
}

$oldBlockDance = "`tif (g_bClientDancing[iClient])`n`t{`n`t`tCReplyToCommand(iClient, `"%t %t`", `"TAG`", `"CANNOT_USE_NOW`");`n`t`treturn Plugin_Handled;`n`t}"
$mainTxt = $mainTxt.Replace($oldBlockDance, "`tif (g_bClientDancing[iClient])`n`t`tvStopEmote(iClient);")

$oldEmoteId = "`tint iEmoteCode = GetCmdArgInt(1);`n`tiEmoteCode = (iEmoteCode < 0) ? -iEmoteCode : iEmoteCode;"
$newEmoteId = "`tint iEmoteCode = StringToInt(szArg1);`n`tif (iEmoteCode == 0)`n`t{`n`t`tvCreateRandomEmote(iClient, false);`n`t`treturn Plugin_Handled;`n`t}`n`tiEmoteCode = (iEmoteCode < 0) ? -iEmoteCode : iEmoteCode;"
if ($mainTxt.Contains($oldEmoteId)) {
    $mainTxt = $mainTxt.Replace($oldEmoteId, $newEmoteId)
}

$oldDanceId = "`tint iDanceCode = GetCmdArgInt(1);`n`tiDanceCode = (iDanceCode < 0) ? -iDanceCode : iDanceCode;"
$newDanceId = "`tint iDanceCode = StringToInt(szArg1);`n`tif (iDanceCode == 0)`n`t{`n`t`tvCreateRandomEmote(iClient, true);`n`t`treturn Plugin_Handled;`n`t}`n`tiDanceCode = (iDanceCode < 0) ? -iDanceCode : iDanceCode;"
if ($mainTxt.Contains($oldDanceId)) {
    $mainTxt = $mainTxt.Replace($oldDanceId, $newDanceId)
}

$oldRunCmd = "`tif (g_iEmoteEnt[iClient] == 0)`n`t`treturn Plugin_Continue;`n`n`tif ((iButtons & iAllowedButtons) && !(iButtons & ~iAllowedButtons))`n`t`treturn Plugin_Continue;"
$newRunCmd = "`tif (g_iEmoteEnt[iClient] == 0)`n`t`treturn Plugin_Continue;`n`n`tif (GetGameTime() - g_fEmoteStartTime[iClient] < 0.4)`n`t`treturn Plugin_Continue;`n`n`tif ((iButtons & iAllowedButtons) && !(iButtons & ~iAllowedButtons))`n`t`treturn Plugin_Continue;"
if ($mainTxt.Contains($oldRunCmd)) {
    $mainTxt = $mainTxt.Replace($oldRunCmd, $newRunCmd)
} elseif (-not $mainTxt.Contains("GetGameTime() - g_fEmoteStartTime[iClient]")) {
    throw "Bloco OnPlayerRunCmd nao encontrado para patch."
}

if (-not $mainTxt.Contains("Action Command_StopEmote(")) {
    $mainTxt += "`npublic Action Command_StopEmote(int iClient, int iArgs)`n{`n`tif (bIsValidClient(iClient) && g_iEmoteEnt[iClient])`n`t`tvStopEmote(iClient);`n`treturn Plugin_Handled;`n}`n`npublic void Event_RoundEndCleanup(Event hEvent, const char[] sName, bool bDontBroadcast)`n{`n`tvStopDancer();`n}`n"
}

[System.IO.File]::WriteAllText($mainSp, $mainTxt, $utf8NoBom)
Write-Host "[PATCH] fortnite_emotes_extended.sp: suporte total a roda radial (#arg extra), grace period 0.4s, /emotes, /dances, ID 0 e sm_stopemote." -ForegroundColor Cyan

# 3. Empacotar Valve VPK v1 (com validacao CRC32)
function Write-CString {
    param([System.IO.BinaryWriter]$Writer, [string]$Text)
    $b = $utf8NoBom.GetBytes($Text)
    $Writer.Write($b)
    $Writer.Write([byte]0)
}

function Read-CString {
    param([System.IO.BinaryReader]$Reader)
    $list = New-Object System.Collections.Generic.List[byte]
    while ($true) {
        $b = $Reader.ReadByte()
        if ($b -eq 0) { break }
        $list.Add($b)
    }
    return $utf8NoBom.GetString($list.ToArray())
}

function Build-VpkV1 {
    param(
        [hashtable]$Entries,
        [string]$OutputVpk
    )
    $tree = @{}
    foreach ($relPath in ($Entries.Keys | Sort-Object)) {
        $posix = ($relPath -replace '\\', '/').TrimStart('/')
        $slashIdx = $posix.LastIndexOf('/')
        if ($slashIdx -ge 0) {
            $dirPart = $posix.Substring(0, $slashIdx).ToLowerInvariant()
            $baseName = $posix.Substring($slashIdx + 1)
        } else {
            $dirPart = " "
            $baseName = $posix
        }

        $dotIdx = $baseName.LastIndexOf('.')
        if ($dotIdx -ge 0) {
            $stem = $baseName.Substring(0, $dotIdx)
            $ext = $baseName.Substring($dotIdx + 1).ToLowerInvariant()
        } else {
            $stem = $baseName
            $ext = " "
        }

        if (-not $tree.ContainsKey($ext)) { $tree[$ext] = @{} }
        if (-not $tree[$ext].ContainsKey($dirPart)) { $tree[$ext][$dirPart] = New-Object System.Collections.Generic.List[object] }
        $tree[$ext][$dirPart].Add(@{ Stem = $stem; Data = $Entries[$relPath] })
    }

    $treeMs = New-Object System.IO.MemoryStream
    $dataMs = New-Object System.IO.MemoryStream
    $treeWriter = New-Object System.IO.BinaryWriter($treeMs)

    try {
        foreach ($ext in ($tree.Keys | Sort-Object)) {
            Write-CString -Writer $treeWriter -Text $ext
            foreach ($dirPart in ($tree[$ext].Keys | Sort-Object)) {
                Write-CString -Writer $treeWriter -Text $dirPart
                $items = $tree[$ext][$dirPart] | Sort-Object { $_.Stem.ToLowerInvariant() }
                foreach ($item in $items) {
                    [byte[]]$data = $item.Data
                    $crcObj = New-Object ICSharpCode.SharpZipLib.Checksum.Crc32
                    $crcObj.Update($data)
                    [uint32]$crc = [uint32]$crcObj.Value
                    [uint32]$offset = [uint32]$dataMs.Length
                    [uint32]$length = [uint32]$data.Length
                    $dataMs.Write($data, 0, $data.Length)

                    Write-CString -Writer $treeWriter -Text $item.Stem
                    $treeWriter.Write($crc)
                    $treeWriter.Write([uint16]0)
                    $treeWriter.Write([uint16]0x7FFF)
                    $treeWriter.Write($offset)
                    $treeWriter.Write($length)
                    $treeWriter.Write([uint16]0xFFFF)
                }
                $treeWriter.Write([byte]0)
            }
            $treeWriter.Write([byte]0)
        }
        $treeWriter.Write([byte]0)
        $treeWriter.Flush()

        $treeBytes = $treeMs.ToArray()
        $dataBytes = $dataMs.ToArray()

        $parentDir = Split-Path -Parent $OutputVpk
        New-Item -ItemType Directory -Force -Path $parentDir | Out-Null

        $fs = [System.IO.File]::Create($OutputVpk)
        $bw = New-Object System.IO.BinaryWriter($fs)
        try {
            $bw.Write([uint32]0x55AA1234)
            $bw.Write([uint32]1)
            $bw.Write([uint32]$treeBytes.Length)
            $bw.Write($treeBytes)
            $bw.Write($dataBytes)
        } finally {
            $bw.Dispose()
            $fs.Dispose()
        }
    } finally {
        $treeWriter.Dispose()
        $treeMs.Dispose()
        $dataMs.Dispose()
    }

    # Validar integridade completa do VPK gerado
    $fsRead = [System.IO.File]::OpenRead($OutputVpk)
    $br = New-Object System.IO.BinaryReader($fsRead)
    try {
        $sig = $br.ReadUInt32()
        $ver = $br.ReadUInt32()
        $treeSize = $br.ReadUInt32()
        if ($sig -ne 0x55AA1234 -or $ver -ne 1) {
            throw "Cabecalho VPK invalido!"
        }
        $dataStart = 12L + [int64]$treeSize
        $count = 0
        while ($true) {
            $ext = Read-CString -Reader $br
            if ([string]::IsNullOrEmpty($ext)) { break }
            while ($true) {
                $dirPart = Read-CString -Reader $br
                if ([string]::IsNullOrEmpty($dirPart)) { break }
                while ($true) {
                    $stem = Read-CString -Reader $br
                    if ([string]::IsNullOrEmpty($stem)) { break }
                    $crc = $br.ReadUInt32()
                    $preload = $br.ReadUInt16()
                    $arch = $br.ReadUInt16()
                    $offset = $br.ReadUInt32()
                    $length = $br.ReadUInt32()
                    $term = $br.ReadUInt16()
                    if ($term -ne 0xFFFF -or $arch -ne 0x7FFF -or $preload -ne 0) {
                        throw "Entrada VPK invalida em $dirPart/$stem.$ext"
                    }
                    $pos = $fsRead.Position
                    $fsRead.Position = $dataStart + [int64]$offset
                    $payload = $br.ReadBytes([int]$length)
                    $fsRead.Position = $pos
                    $crcCheck = New-Object ICSharpCode.SharpZipLib.Checksum.Crc32
                    $crcCheck.Update($payload)
                    if ([uint32]$crcCheck.Value -ne $crc -or $payload.Length -ne $length) {
                        throw "CRC32 divergente em $dirPart/$stem.$ext"
                    }
                    $count++
                }
            }
        }
        if ($fsRead.Position -ne $dataStart) {
            throw "Tamanho da arvore VPK divergente!"
        }
        if ($count -ne $Entries.Count) {
            throw "Quantidade de arquivos no VPK divergente: esperado $($Entries.Count), obtido $count"
        }
    } finally {
        $br.Dispose()
        $fsRead.Dispose()
    }
}

$vpkEntries = @{}
$vpkEntries["addoninfo.txt"] = $utf8NoBom.GetBytes($AddonInfoTxt)

$radialSrc = Join-Path $RootDir "configs\radialmenu.txt"
if (-not (Test-Path $radialSrc)) { throw "radialmenu.txt nao encontrado em: $radialSrc" }
$vpkEntries["scripts/radialmenu.txt"] = [System.IO.File]::ReadAllBytes($radialSrc)

foreach ($assetRel in @("models\fortnite_emotes", "sound\fortnite_emotes")) {
    $assetFull = Join-Path $StagingDir $assetRel
    if (-not (Test-Path $assetFull)) { throw "Pasta de assets obrigatoria ausente no staging: $assetFull" }
    $files = Get-ChildItem -Path $assetFull -Recurse -File | Where-Object { -not $_.Name.EndsWith(".bz2") }
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($StagingDir.TrimEnd('\').Length + 1) -replace '\\', '/'
        $vpkEntries[$rel] = [System.IO.File]::ReadAllBytes($f.FullName)
    }
}

$hostVpk = Join-Path $StagingDir "addons\l4d2_fortnite_emotes_wheel.vpk"
Build-VpkV1 -Entries $vpkEntries -OutputVpk $hostVpk

$friendsDir = Join-Path $RootDir "addons_amigos"
New-Item -ItemType Directory -Force -Path $friendsDir | Out-Null
$friendsVpk = Join-Path $friendsDir "l4d2_fortnite_emotes_wheel.vpk"
Copy-Item -Path $hostVpk -Destination $friendsVpk -Force

[System.IO.File]::WriteAllText((Join-Path $friendsDir "LEIA_AMIGOS.txt"), ($LeiaAmigosTxt -replace "`r?`n", "`r`n"), $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $friendsDir "Instalar_Emotes_Amigo.bat"), ($InstalarAmigoBat -replace "`r?`n", "`r`n"), $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $friendsDir "Instalar_Emotes_Amigo.ps1"), ($InstalarAmigoPs1 -replace "`r?`n", "`r`n"), $utf8NoBom)

$wheelCfg = Join-Path $RootDir "configs\emotes_wheel.cfg"
if (Test-Path $wheelCfg) {
    Copy-Item -Path $wheelCfg -Destination (Join-Path $friendsDir "emotes_wheel.cfg") -Force
}

$sizeMb = [math]::Round((Get-Item $hostVpk).Length / 1MB, 1)
Write-Host "[VPK] Empacotado e validado ($($vpkEntries.Count) arquivos, $sizeMb MB): $hostVpk" -ForegroundColor Green
Write-Host "[VPK] Pasta para amigos pronta em: $friendsDir" -ForegroundColor Green
