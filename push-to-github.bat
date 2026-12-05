@echo off
REM ============================================================
REM  Backrooms - push this repo to YOUR GitHub repository
REM ============================================================
REM  This uses YOUR local git and YOUR GitHub credentials.
REM  No credentials are stored in this script.
REM
REM  One-time setup on GitHub:
REM    1. Create an empty repo at github.com (no README).
REM    2. Copy its URL, e.g. https://github.com/you/backrooms.git
REM
REM  Then run:  push-to-github.bat https://github.com/you/backrooms.git
REM ============================================================

setlocal
set "REMOTE_URL=%~1"

if "%REMOTE_URL%"=="" (
  echo Usage: push-to-github.bat ^<github-repo-url^>
  echo Example: push-to-github.bat https://github.com/you/backrooms.git
  endlocal
  pause
  exit /b 1
)

where git >nul 2>nul
if errorlevel 1 (
  echo Git is not installed or not on PATH. Install from https://git-scm.com
  endlocal
  pause
  exit /b 1
)

if not exist ".git" (
  echo Initializing git repository...
  git init
  git add .
  git commit -m "Initial commit: Backrooms mobile"
)

git remote remove github 2>nul
git remote add github "%REMOTE_URL%"

echo Pushing current branch to GitHub...
git push -u github HEAD

if errorlevel 1 (
  echo.
  echo Push FAILED. Check the URL and that you have access ^(you may be prompted to log in^).
) else (
  echo.
  echo Push complete to %REMOTE_URL%
)

endlocal
pause
