@echo off
rem Double-click: sets up whatever is missing, then starts the game. Nothing has to be installed; everything lands in this folder.
rem In a terminal, words go on to play.py, for example: play.bat check
setlocal
cd /d "%~dp0"
set "UV=uv"
where uv >nul 2>nul
if not errorlevel 1 goto go
set "UV=%~dp0.local\uv\uv.exe"
set "UV_CACHE_DIR=%~dp0.local\uv\cache"
set "UV_PYTHON_INSTALL_DIR=%~dp0.local\uv\python"
if exist "%UV%" goto go
echo Downloading uv, the tool that sets everything up (about 25 MB) ...
if not exist ".local\uv" mkdir ".local\uv"
"%SystemRoot%\System32\curl.exe" -sSfL -o ".local\uv\uv.zip" "https://github.com/astral-sh/uv/releases/download/0.14.0/uv-x86_64-pc-windows-msvc.zip" || goto failed
"%SystemRoot%\System32\certutil.exe" -hashfile ".local\uv\uv.zip" SHA256 | "%SystemRoot%\System32\findstr.exe" /i "4599e5fcab7f4eb1c1524c2ead0a95f825971b5d32015cdc22477193b4b7e27f" >nul || goto failed
"%SystemRoot%\System32\tar.exe" -xf ".local\uv\uv.zip" -C ".local\uv" || goto failed
del ".local\uv\uv.zip"
if not exist "%UV%" goto failed
:go
"%UV%" run play.py %*
set "CODE=%ERRORLEVEL%"
if not "%CODE%"=="0" if "%~1"=="" pause
exit /b %CODE%
:failed
echo The download did not work. Check your internet connection and try again.
if exist ".local\uv\uv.zip" del ".local\uv\uv.zip"
if "%~1"=="" pause
exit /b 1
