@echo off
rem Transcribe cropped formulas to editable LaTeX for study notes.
setlocal
where pwsh.exe >nul 2>nul
if errorlevel 1 (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_formula_ocr.ps1" %*
) else (
    pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_formula_ocr.ps1" %*
)
exit /b %errorlevel%
