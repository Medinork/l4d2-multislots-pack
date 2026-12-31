@echo off
title L4D2 Multislots Launcher (8 Slots - Modo Seguro VAC)
setlocal

set "ROOT=%~dp0"
set "STAGING=%ROOT%l4d2_multislots_staging"
set "PATH_FILE=%ROOT%l4d2_path.txt"

if not exist "%PATH_FILE%" (
    echo [ERRO] Arquivo l4d2_path.txt nao encontrado.
    echo Execute setup_l4d2_multislots.ps1 primeiro.
    pause
    exit /b 1
)

set /p L4D2_DIR=<"%PATH_FILE%"
set "GAME_ROOT=%L4D2_DIR%\.."

if /i "%~1"=="--clean-only" goto :CLEANUP

if not exist "%STAGING%\addons" (
    echo [ERRO] Pasta l4d2_multislots_staging\addons nao encontrada.
    echo Execute setup_l4d2_multislots.ps1 primeiro.
    pause
    exit /b 1
)

if not exist "%GAME_ROOT%\left4dead2.exe" (
    echo [ERRO] Executavel left4dead2.exe nao encontrado em "%GAME_ROOT%".
    echo Verifique o caminho salvo em l4d2_path.txt ou rode setup_l4d2_multislots.ps1 novamente.
    pause
    exit /b 1
)

tasklist /FI "IMAGENAME eq left4dead2.exe" 2>nul | find /I "left4dead2.exe" >nul
if not errorlevel 1 (
    echo [ERRO] O Left 4 Dead 2 ja esta aberto. Feche o jogo antes de iniciar o launcher.
    pause
    exit /b 1
)

echo [1/3] Injetando mod Multislots + Fortnite Emotes em "%L4D2_DIR%"...
xcopy /E /I /Y "%STAGING%\addons" "%L4D2_DIR%\addons" >nul
if errorlevel 1 (
    echo [ERRO] Falha ao copiar pasta addons para "%L4D2_DIR%".
    pause
    exit /b 1
)
xcopy /E /I /Y "%STAGING%\cfg" "%L4D2_DIR%\cfg" >nul
if errorlevel 1 (
    echo [ERRO] Falha ao copiar pasta cfg para "%L4D2_DIR%".
    pause
    exit /b 1
)
if exist "%STAGING%\models\fortnite_emotes" (
    xcopy /E /I /Y "%STAGING%\models\fortnite_emotes" "%L4D2_DIR%\models\fortnite_emotes" >nul
    if errorlevel 1 (
        echo [ERRO] Falha ao copiar models\fortnite_emotes para "%L4D2_DIR%".
        pause
        exit /b 1
    )
)
if exist "%STAGING%\sound\fortnite_emotes" (
    xcopy /E /I /Y "%STAGING%\sound\fortnite_emotes" "%L4D2_DIR%\sound\fortnite_emotes" >nul
    if errorlevel 1 (
        echo [ERRO] Falha ao copiar sound\fortnite_emotes para "%L4D2_DIR%".
        pause
        exit /b 1
    )
)

echo [2/3] Iniciando Left 4 Dead 2 com -insecure -console -condebug +sv_setmax 31 -maxplayers 31 +exec emotes_wheel.cfg...
echo (Roda de Emotes: [V] Dancinhas ^| [B] Emotes ^| [N] Dancas Extras ^| Chat: /emote)
echo (Feche o jogo normalmente pelo menu para a limpeza automatica VAC funcionar!)
start /wait "" "%GAME_ROOT%\left4dead2.exe" -insecure -console -condebug +sv_setmax 31 -maxplayers 31 +exec emotes_wheel.cfg

:CLEANUP
echo [3/3] Salvando logs de erro da sessao e limpando arquivos do mod (VAC)...
set "LOGS_OUT=%ROOT%logs_sessao"
if not exist "%LOGS_OUT%" mkdir "%LOGS_OUT%"
if exist "%L4D2_DIR%\addons\sourcemod\logs" (
    xcopy /E /I /Y "%L4D2_DIR%\addons\sourcemod\logs" "%LOGS_OUT%\sourcemod_logs" >nul 2>&1
)
if exist "%L4D2_DIR%\console.log" (
    copy /Y "%L4D2_DIR%\console.log" "%LOGS_OUT%\console.log" >nul 2>&1
    del /F /Q "%L4D2_DIR%\console.log" >nul 2>&1
)
if exist "%L4D2_DIR%\addons\metamod" rmdir /S /Q "%L4D2_DIR%\addons\metamod"
if exist "%L4D2_DIR%\addons\sourcemod" rmdir /S /Q "%L4D2_DIR%\addons\sourcemod"
if exist "%L4D2_DIR%\addons\l4dtoolz" rmdir /S /Q "%L4D2_DIR%\addons\l4dtoolz"
if exist "%L4D2_DIR%\addons\metamod.vdf" del /F /Q "%L4D2_DIR%\addons\metamod.vdf"
if exist "%L4D2_DIR%\addons\metamod_x64.vdf" del /F /Q "%L4D2_DIR%\addons\metamod_x64.vdf"
if exist "%L4D2_DIR%\addons\l4dtoolz.dll" del /F /Q "%L4D2_DIR%\addons\l4dtoolz.dll"
if exist "%L4D2_DIR%\addons\l4dtoolz.vdf" del /F /Q "%L4D2_DIR%\addons\l4dtoolz.vdf"
if exist "%L4D2_DIR%\addons\l4dtoolz.so" del /F /Q "%L4D2_DIR%\addons\l4dtoolz.so"
if exist "%L4D2_DIR%\addons\l4d2_fortnite_emotes_wheel.vpk" del /F /Q "%L4D2_DIR%\addons\l4d2_fortnite_emotes_wheel.vpk"
if exist "%L4D2_DIR%\cfg\listenserver.cfg" del /F /Q "%L4D2_DIR%\cfg\listenserver.cfg"
if exist "%L4D2_DIR%\cfg\emotes_wheel.cfg" del /F /Q "%L4D2_DIR%\cfg\emotes_wheel.cfg"
if exist "%L4D2_DIR%\cfg\sourcemod" rmdir /S /Q "%L4D2_DIR%\cfg\sourcemod"
if exist "%L4D2_DIR%\models\fortnite_emotes" rmdir /S /Q "%L4D2_DIR%\models\fortnite_emotes"
if exist "%L4D2_DIR%\sound\fortnite_emotes" rmdir /S /Q "%L4D2_DIR%\sound\fortnite_emotes"

set "CLEAN_OK=1"
if exist "%L4D2_DIR%\addons\metamod" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\addons\sourcemod" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\addons\l4dtoolz.dll" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\addons\l4dtoolz.vdf" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\addons\metamod.vdf" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\addons\l4d2_fortnite_emotes_wheel.vpk" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\cfg\emotes_wheel.cfg" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\cfg\sourcemod" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\models\fortnite_emotes" set "CLEAN_OK=0"
if exist "%L4D2_DIR%\sound\fortnite_emotes" set "CLEAN_OK=0"

if "%CLEAN_OK%"=="1" (
    echo [OK] Limpeza concluida! Seu L4D2 esta 100%% limpo para servidores oficiais com VAC.
) else (
    echo [AVISO] Alguns arquivos do mod nao puderam ser removidos ^(jogo ainda aberto?^).
    echo Feche o Left 4 Dead 2 completamente e rode: Jogar_L4D2_Multislots.bat --clean-only
)
pause
