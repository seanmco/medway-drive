@echo off
rem Starts Medway Drive with the Godot 4.8 that winget installed.
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8. Open Godot, choose Import, and pick project.godot in this folder.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0"
