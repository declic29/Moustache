@echo off
rem Lance le jeu sur Windows depuis le dossier source.
rem lovec.exe affiche une console avec le journal ; sinon love.exe.
rem Si LOVE est installe ailleurs : set LOVE_DIR=C:\chemin\vers\LOVE avant de lancer.
setlocal
if not defined LOVE_DIR set "LOVE_DIR=C:\Program Files\LOVE"
set "GAME=%~dp0.."
if exist "%LOVE_DIR%\lovec.exe" (
  "%LOVE_DIR%\lovec.exe" "%GAME%"
) else if exist "%LOVE_DIR%\love.exe" (
  "%LOVE_DIR%\love.exe" "%GAME%"
) else (
  echo LOVE introuvable dans "%LOVE_DIR%".
  echo Definissez LOVE_DIR ou installez LOVE 11.5.
  pause
)
