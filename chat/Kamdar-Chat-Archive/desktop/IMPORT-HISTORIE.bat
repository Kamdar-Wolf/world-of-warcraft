@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo Nejdrive ukonci START.bat. Pridava zpravy, nic nemaze.
set "OLD=%~1"
if not defined OLD set /p "OLD=Cesta ke stare slozce Archiv nebo souboru: "
set "OLD=%OLD:"=%"
if not defined OLD exit /b 1
where py >nul 2>nul
if errorlevel 1 (python -u archive.py --import-history "%OLD%") else (py -3 -u archive.py --import-history "%OLD%")
pause
