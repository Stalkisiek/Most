@echo off
setlocal
cd /d "%~dp0"
echo Zamknij Most przed naprawa. Trwa sprawdzanie lokalnych modeli...
if not exist ".tools\bin\uv.exe" (
  python -m pip install --target .tools uv==0.14.0 || goto problem
)
if not exist ".venv\Scripts\python.exe" (
  .tools\bin\uv.exe venv --python 3.12 .venv || goto problem
)
.tools\bin\uv.exe pip install --python .venv\Scripts\python.exe -r requirements.txt || goto problem
.venv\Scripts\python.exe setup.py || goto problem
echo Gotowe. Otworz Most.
exit /b 0
:problem
echo Naprawa nie powiodla sie. Sprawdz polaczenie i komunikat powyzej.
pause
exit /b 1
