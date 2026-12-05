@echo off
rem Launcher for ws-scrcpy. Edit the three variables below for your machine.
rem Registered as a scheduled task for logon auto-start.

set "WS_ROOT=D:\ws-scrcpy"
set "ADB_DIR=D:\mumu\MuMu Player 12\nx_main"
set "NODE_EXE=C:\Users\46269\Nodejs\node.exe"

set "PATH=%ADB_DIR%;%PATH%"
set "WS_SCRCPY_CONFIG=%WS_ROOT%\config.yaml"

adb connect 127.0.0.1:16384 >nul 2>&1
adb connect 127.0.0.1:16416 >nul 2>&1
adb connect 127.0.0.1:16480 >nul 2>&1

cd /d %WS_ROOT%\dist
"%NODE_EXE%" index.js
