@echo off
rem Lance le jeu (double-clic dans l'explorateur, ou depuis un terminal).
rem Godot 4.7.2 est cherche dans la variable GODOT, sinon a cote du projet : ..\Godot 4.7.2\
rem Les options de debug passent apres -- , par exemple :  "Lancer le jeu.bat" -- --demo-adventurers
setlocal
set "ROOT=%~dp0"
if not defined GODOT set "GODOT=%ROOT%..\Godot 4.7.2\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
	echo Godot 4.7.2 est introuvable : "%GODOT%"
	echo Installez Godot 4.7.2 standard ^(pas .NET^) dans ce dossier, ou definissez la variable GODOT.
	pause
	exit /b 1
)
rem Importe les ressources nouvelles ou modifiees (indispensable apres un clone ou un git pull).
"%GODOT%" --headless --path "%ROOT%." --import >nul 2>&1
start "" "%GODOT%" --path "%ROOT%." %*
