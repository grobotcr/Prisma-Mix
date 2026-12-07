@echo off
cd /d "%~dp0.."
where node >nul 2>&1 || (echo Instala Node.js 20 o posterior para abrir PRISMA MIX. & pause & exit /b 1)
node windows/desktop.mjs
pause
