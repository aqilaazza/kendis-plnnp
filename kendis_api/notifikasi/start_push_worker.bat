@echo off
title Kendis Push Worker
cd /d "%~dp0"
"C:\laragon\bin\php\php-8.3.16-nts-Win32-vs16-x64\php.exe" push_worker.php
echo.
echo Worker berhenti. Tekan tombol apa saja untuk menutup.
pause >nul
