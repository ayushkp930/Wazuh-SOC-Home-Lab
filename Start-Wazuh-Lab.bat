@echo off
setlocal
set "SCRIPT=%~dp0Start-Wazuh-Lab.ps1"
if not exist "%SCRIPT%" (
  echo ERROR: Start-Wazuh-Lab.ps1 was not found next to this launcher.
  echo Keep both files in the same folder.
  pause
  exit /b 1
)
powershell.exe -NoProfile -File "%SCRIPT%"
if errorlevel 1 pause
endlocal


