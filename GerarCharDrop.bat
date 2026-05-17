@echo off
setlocal
cd /d "%~dp0"
echo.
echo ==========================================
echo  Gerador de CharGameDrop por nome de item
echo  SnowDEV
echo ==========================================
echo.
echo Pasta: %cd%
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0GerarCharDrop.ps1"
if errorlevel 1 (
    echo.
    echo Ocorreu um erro. Veja a mensagem acima.
    pause
)
endlocal
