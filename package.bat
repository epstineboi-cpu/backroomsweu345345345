@echo off
REM ============================================================
REM  Backrooms - package source into a downloadable .zip
REM ============================================================
REM  Produces build\backrooms-src.zip containing the whole
REM  project (excluding build artifacts and the .git folder),
REM  ready to upload to GitHub or attach to a release.
REM  Requires Windows PowerShell (built in on Windows 10/11).
REM ============================================================

setlocal
set "OUTDIR=build"
set "ZIP=%OUTDIR%\backrooms-src.zip"
set "STAGE=%OUTDIR%\_stage"

if not exist "%OUTDIR%" mkdir "%OUTDIR%"
if exist "%STAGE%" rmdir /s /q "%STAGE%"
mkdir "%STAGE%"

echo Staging files...
robocopy "." "%STAGE%" /E /XD ".git" "build" ".godot" ".import" /XF "*.apk" "*.aab" "*.pck" >nul

if exist "%ZIP%" del "%ZIP%"

echo Creating %ZIP% ...
powershell -NoProfile -Command "Compress-Archive -Path '%STAGE%\*' -DestinationPath '%ZIP%' -Force"

rmdir /s /q "%STAGE%"

if exist "%ZIP%" (
  echo.
  echo Package complete: %ZIP%
) else (
  echo.
  echo Packaging FAILED. Ensure PowerShell is available.
)

endlocal
pause
