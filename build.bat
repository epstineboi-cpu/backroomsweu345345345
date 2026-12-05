@echo off
REM ============================================================
REM  Backrooms - local Android build script (Windows)
REM ============================================================
REM  Requirements:
REM    1. Godot 4.3 installed and on your PATH (or edit GODOT below)
REM    2. Android export templates installed in Godot
REM       (Editor > Manage Export Templates > Download and Install)
REM    3. An Android export preset named "Android" in Godot
REM       (Project > Export > Add > Android, keep the name "Android")
REM ============================================================

setlocal

REM --- Edit this if godot is not on your PATH ---
set "GODOT=godot"

set "OUTDIR=build"
set "OUTFILE=%OUTDIR%\backrooms.apk"

if not exist "%OUTDIR%" mkdir "%OUTDIR%"

echo Importing assets...
"%GODOT%" --headless --path . --import

echo Exporting Android APK...
"%GODOT%" --headless --path . --export-debug "Android" "%OUTFILE%"

if exist "%OUTFILE%" (
  echo.
  echo Build complete: %OUTFILE%
) else (
  echo.
  echo Build FAILED. Check that Godot is on PATH and the "Android" export preset exists.
)

endlocal
pause
