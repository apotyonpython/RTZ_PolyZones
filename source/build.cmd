@echo off
setlocal
if "%~1"=="" (
  echo Usage in an x64 Native Tools Command Prompt: build.cmd "path\to\VISE-1.0.1\sdk\include"
  exit /b 1
)
cl.exe /nologo /std:c++20 /O2 /W4 /EHsc /MT /LD /I"%~1" "%~dp0rtz-pz-cursor.cpp" user32.lib /link /OUT:"%~dp0..\plugins\rtz-pz-cursor.asi" /IMPLIB:rtz-pz-cursor.lib /INCREMENTAL:NO
exit /b %errorlevel%
