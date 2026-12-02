@echo off
rem Construit build\laventurier.love (voir build_love.ps1).
rem ExecutionPolicy Bypass s'applique uniquement a ce lancement.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_love.ps1" %*
pause
