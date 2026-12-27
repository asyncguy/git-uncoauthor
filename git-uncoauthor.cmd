@echo off
setlocal
rem Use Git's own bash: "bash" on PATH is often the WSL one.
set "UNCOAUTHOR_EXEC="
for /f "delims=" %%i in ('git --exec-path 2^>nul') do set "UNCOAUTHOR_EXEC=%%i"
if not defined UNCOAUTHOR_EXEC (
  echo git-uncoauthor: Git for Windows was not found on PATH >&2
  exit /b 1
)
for %%i in ("%UNCOAUTHOR_EXEC%\..\..\..") do set "UNCOAUTHOR_GIT=%%~fi"
"%UNCOAUTHOR_GIT%\bin\bash.exe" "%~dp0git-uncoauthor" %*
exit /b %ERRORLEVEL%
