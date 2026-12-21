@echo off
setlocal
cd /d "%~dp0"
set "PYTHON=%LOCALAPPDATA%\Python\pythoncore-3.14-64\python.exe"
if exist "%PYTHON%" goto found
set "PYTHON=py"
py -c "import sys; assert sys.version_info >= (3,10)" >nul 2>&1
if not errorlevel 1 goto found
set "PYTHON=python"
python -c "import sys; assert sys.version_info >= (3,10)" >nul 2>&1
if not errorlevel 1 goto found
echo Please install Python 3.12 or newer from python.org, then run Start.cmd again.
pause
exit /b 1
:found
if exist ".venv\Scripts\python.exe" goto local
"%PYTHON%" -c "import flask,pymysql" >nul 2>&1
if not errorlevel 1 goto run
:install
echo Preparing a local Python environment...
"%PYTHON%" -m venv .venv
if errorlevel 1 goto fail
:local
set "PYTHON=.venv\Scripts\python.exe"
"%PYTHON%" -c "import flask,pymysql,cryptography" >nul 2>&1
if not errorlevel 1 goto run
"%PYTHON%" -m pip install -r requirements.txt
if errorlevel 1 goto fail
:run
"%PYTHON%" website\app.py
if errorlevel 43 goto install
pause
exit /b
:fail
echo Setup failed. Check your internet connection and read README.md.
pause
exit /b 1
