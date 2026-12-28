@echo off
chcp 65001 >nul
setlocal
title Carnal Instinct 简体中文汉化一键安装 (v0.3.1-qwen4)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_installer\install.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
    echo [失败] 安装过程中出现错误（退出码: %EXIT_CODE%）。
)
if /I not "%CI_NO_PAUSE%"=="1" pause
exit /b %EXIT_CODE%
