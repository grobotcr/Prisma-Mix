@echo off
cd /d "%~dp0"
if not exist .venv\Scripts\python.exe py -3 -m venv .venv
.venv\Scripts\python -m pip install numpy scipy sounddevice || exit /b 1
echo Motor de medicion preparado. Abre Prisma-Mix.cmd.
pause
