# install.ps1 — Windows 一键安装，需管理员权限执行
# 用法: 以管理员身份打开 PowerShell，运行 windows/install.ps1
#Requires -RunAsAdministrator

$ErrorActionPreference = "Stop"
$Dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallDir = "$env:ProgramData\stop-360"

Write-Host "[1/4] 创建安装目录 $InstallDir"
if (!(Test-Path $InstallDir)) { New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null }

Write-Host "[2/4] 复制脚本"
Copy-Item "$Dir\stop-360.ps1" "$InstallDir\stop-360.ps1" -Force

Write-Host "[3/4] 创建计划任务（开机自动运行）"
$action = New-ScheduledTaskAction `
    -Execute "powershell.exe" `
    -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$InstallDir\stop-360.ps1`""
$trigger = New-ScheduledTaskTrigger -AtStartup
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable
$principal = New-ScheduledTaskPrincipal `
    -UserId "SYSTEM" `
    -LogonType ServiceAccount `
    -RunLevel Highest
Register-ScheduledTask `
    -TaskName "stop-360" `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Principal $principal `
    -Force | Out-Null

Write-Host "[4/4] 写入手动回退命令 stop360 到 PowerShell Profile"
$profileDir = Split-Path -Parent $PROFILE
if (!(Test-Path $profileDir)) { New-Item -ItemType Directory -Path $profileDir -Force | Out-Null }
$func = @'

# 手动回退：一键停 360 服务和进程
function stop360 {
    $procs = @("360SafeDaemon","360Tray","360safe","ZhuDongFangYu","QHSafeTray","qhsafemain")
    $svcs  = @("360HIPS","360SafeSvc","Qihoo360Service","LiveUpdate360")
    foreach ($s in $svcs) { Stop-Service -Name $s -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Seconds 2
    foreach ($p in $procs) { Stop-Process -Name $p -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Seconds 2
    $alive = $false
    foreach ($p in $procs) {
        if (Get-Process -Name $p -ErrorAction SilentlyContinue) {
            Write-Host "ERROR: $p still running" -ForegroundColor Red
            $alive = $true
        }
    }
    if (-not $alive) { Write-Host "360 stopped" -ForegroundColor Green }
}
'@
if (-not (Select-String -Path $PROFILE -Pattern "function stop360" -Quiet -ErrorAction SilentlyContinue)) {
    Add-Content -Path $PROFILE -Value $func
    Write-Host "  已写入 $PROFILE，新终端输入 stop360 即可手动执行"
} else {
    Write-Host "  $PROFILE 中已有 stop360 函数，跳过"
}

Write-Host ""
Write-Host "安装完成。下次开机后 360 将在联网后自动停止。" -ForegroundColor Green
Write-Host "日志: C:\ProgramData\stop-360\stop-360.log"
Write-Host "手动停止: 新终端输入 stop360"
Write-Host ""
Write-Host "注意: Windows 版 360 有内核级自保护，如果 stop-360 日志报 ERROR，" -ForegroundColor Yellow
Write-Host "      需要在 360 设置中关闭'自我保护'后再试。" -ForegroundColor Yellow
