@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Kamdar Chat Archive 1.5.0
echo.
echo KCA 1.5.0 - lokalni archiv
echo Nejdrive vypni pripadny starsi START.bat, at je volny port 8765.
echo.
echo Opticky prenos cte obraz viditelne plochy pouze v pameti.
echo Uklada jen zpravy z KCA barevneho kodu, zadne snimky obrazovky.
choice /C AN /N /M "Zapnout opticky prenos? [A/N] "
if errorlevel 2 (
    set "OPT="
) else (
    set "OPT=--optical"
)
where py >nul 2>nul
if errorlevel 1 (
  python -u archive.py %OPT% %*
) else (
  py -3 -u archive.py %OPT% %*
)
echo.
echo Server byl ukoncen. Diagnostika: %LOCALAPPDATA%\Kamdar Chat Archive\Archiv\KCA-diagnostika.log
pause
