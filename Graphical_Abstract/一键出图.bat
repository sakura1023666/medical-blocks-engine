@echo off
setlocal
cd /d "%~dp0"
where python >nul 2>nul
if errorlevel 1 (
  echo Python not found.
  exit /b 1
)
python scripts\one_click.py %*
endlocal
