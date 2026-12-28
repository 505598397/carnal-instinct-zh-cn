@echo off
chcp 65001 >nul
setlocal
title Carnal Instinct 汉化诊断日志一键导出
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_installer\export_diagnostics.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
    echo [失败] 导出诊断日志时出现错误（退出码: %EXIT_CODE%）。
)
if /I not "%CI_NO_PAUSE%"=="1" pause
exit /b %EXIT_CODE%
