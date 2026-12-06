@echo off
setlocal
set "APPDIR=%~dp0"
if "%APPDIR:~-1%"=="\" set "APPDIR=%APPDIR:~0,-1%"
set "PS1=%APPDIR%\Nextena_Launcher.ps1"

if not exist "%PS1%" (
    echo Nextena_Launcher.ps1 not found in "%APPDIR%".
    pause
    exit /b 1
)

start "" /B powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File "%PS1%" -AppDir "%APPDIR%"
exit /b 0
