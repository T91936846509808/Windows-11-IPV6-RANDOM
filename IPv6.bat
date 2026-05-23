@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

:: ==========================================
:: 配置區 (Configuration)
:: ==========================================
set "AdapterName=乙太網路"
set "MaxWait=15"

:: 簡約現代色彩配置 (Modern Terminal Palette)
for /F "delims=#" %%E in ('"prompt #$E# & echo on & for %%b in (1) do rem"') do set "ESC=%%E"
set "cCyan=%ESC%[96m"
set "cGray=%ESC%[90m"
set "cGreen=%ESC%[92m"
set "cYellow=%ESC%[93m"
set "cRed=%ESC%[91m"
set "cReset=%ESC%[0m"

:: ==========================================
:: 權限檢查 (UAC Elevation)
:: ==========================================
net session >nul 2>&1 || (
    echo %cYellow%[*] 正在請求管理員權限...%cReset%
    powershell -NoProfile -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

:: PowerShell 預定義指令 (KISS: 避免在迴圈中重複寫長字串)
set "PS_GET_IP=(Get-NetIPAddress -InterfaceAlias '%AdapterName%' -AddressFamily IPv6 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^fe80|^::' }).IPAddress"

:: 1. 驗證網卡是否存在
powershell -NoProfile -Command "if (-not (Get-NetAdapter -Name '%AdapterName%' -ErrorAction SilentlyContinue)) { exit 1 }"
if errorlevel 1 (
    echo %cRed%[-] 錯誤: 找不到網卡「%AdapterName%」，請檢查腳本配置。%cReset%
    pause & exit /b
)

:: 首次啟動旗標 (用於啟動時自動執行一次刷新)
set "AutoRun=1"

:Home
cls
echo %cCyan%IPv6 刷新工具%cReset%
echo %cGray%────────────────────────────────────────%cReset%
echo 網卡名稱 : %AdapterName%

:: 取得並顯示當前 IP
set "CurrentIP="
for /f "delims=" %%I in ('powershell -NoProfile -Command "%PS_GET_IP%"') do set "CurrentIP=%%I"
if not defined CurrentIP set "CurrentIP=無"
echo 目前 IPv6: %cGreen%%CurrentIP%%cReset%
echo.

:: 首次啟動自動跳轉刷新
if "%AutoRun%"=="1" (
    set "AutoRun=0"
    goto ActionRefresh
)

:Menu
echo %cGray%────────────────────────────────────────%cReset%
echo %cCyan%[R]%cReset% 刷新  %cCyan%[O]%cReset% 開啟  %cCyan%[C]%cReset% 關閉  %cGray%[E]%cReset% 離開
echo.
choice /C ROCE /N /M "請選擇操作: "
if errorlevel 4 exit /b
if errorlevel 3 goto ActionDisable
if errorlevel 2 goto ActionEnable
if errorlevel 1 goto ActionRefresh

:: ==========================================
:: 操作邏輯區 (Actions)
:: ==========================================

:ActionRefresh
set "OldIP=%CurrentIP%"
echo %cYellow%[*] 正在重啟 IPv6 綁定...%cReset%
powershell -NoProfile -Command "Disable-NetAdapterBinding -Name '%AdapterName%' -ComponentID ms_tcpip6; Enable-NetAdapterBinding -Name '%AdapterName%' -ComponentID ms_tcpip6" >nul 2>&1

echo %cYellow%[*] 等待新地址分配...%cReset%
set "Elapsed=0"
set "NewIP="

:WaitLoop
timeout /t 1 >nul
set /a "Elapsed+=1"

for /f "delims=" %%I in ('powershell -NoProfile -Command "%PS_GET_IP%"') do set "NewIP=%%I"

if defined NewIP (
    if not "%NewIP%"=="%OldIP%" goto Success
)
if %Elapsed% geq %MaxWait% goto Timeout
goto WaitLoop

:Success
echo %cGreen%[+] 刷新成功! (耗時 %Elapsed% 秒)%cReset%
goto ShowResult

:Timeout
echo %cRed%[-] 等待逾時，請檢查網路連接狀態。%cReset%
goto ShowResult

:ShowResult
if not defined NewIP set "NewIP=無"
echo 新的 IPv6: %cGreen%%NewIP%%cReset%
echo.
goto Menu

:ActionEnable
echo %cYellow%[*] 正在開啟 IPv6...%cReset%
powershell -NoProfile -Command "Enable-NetAdapterBinding -Name '%AdapterName%' -ComponentID ms_tcpip6"
timeout /t 2 >nul
goto Home

:ActionDisable
echo %cYellow%[*] 正在關閉 IPv6...%cReset%
powershell -NoProfile -Command "Disable-NetAdapterBinding -Name '%AdapterName%' -ComponentID ms_tcpip6"
timeout /t 2 >nul
goto Home