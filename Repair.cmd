@echo off
setlocal
cd /d "%~dp0"
echo Close Most before running this script. Checking local models...
if not exist ".tools\bin\uv.exe" (
  python -m pip install --target .tools uv==0.14.0 || goto problem
)
if not exist ".venv\Scripts\python.exe" (
  .tools\bin\uv.exe venv --python 3.12 .venv || goto problem
)
.tools\bin\uv.exe pip install --python .venv\Scripts\python.exe -r requirements.txt || goto problem
.venv\Scripts\python.exe setup.py || goto problem
echo Setup complete. Run Most.cmd to start the app.
exit /b 0
:problem
echo Setup failed. Check your internet connection and the message above.
echo Press any key to close this window.
pause >nul
exit /b 1
