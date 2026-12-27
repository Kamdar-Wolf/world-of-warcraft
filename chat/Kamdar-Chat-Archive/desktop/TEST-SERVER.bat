@echo off
chcp 65001 >nul
echo Test lokalniho serveru na portu 8765:
powershell -NoProfile -Command "try { Invoke-RestMethod -Uri 'http://127.0.0.1:8765/health' -TimeoutSec 5 | ConvertTo-Json } catch { Write-Host ('CHYBA: ' + $_.Exception.Message); exit 1 }"
echo.
pause
