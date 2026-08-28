# stop-360.ps1
# 开机后等待联网，等企业 NAC 准入检查通过，再停止 360 服务和进程。
# 日志: C:\ProgramData\stop-360\stop-360.log
#
# 注意: Windows 版 360 有内核级自保护，Stop-Service / Stop-Process
# 可能被拦截。如果脚本日志报 ERROR，需要在 360 客户端设置中
# 关闭"自我保护"后再运行，或改用 sc config 设服务启动类型为手动。

$ErrorActionPreference = "SilentlyContinue"

# ---- 可配置项 ----
$NacWait = 60
$NetInterval = 5
$NetTimeout = 600
# 360 服务名（按实际版本增减）
$Services = @("360HIPS", "360SafeSvc", "Qihoo360Service", "LiveUpdate360")
# 360 进程名（不带 .exe，按实际版本增减）
$Processes = @("360SafeDaemon", "360Tray", "360safe", "ZhuDongFangYu", "QHSafeTray", "qhsafemain")
# ------------------

$LogDir = "$env:ProgramData\stop-360"
if (!(Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }
$LogFile = "$LogDir\stop-360.log"

function Log([string]$msg) {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -Path $LogFile -Value "$ts $msg"
}

Log "=== stop-360 started ==="

# 1. 等待联网
$elapsed = 0
$connected = $false
while ($elapsed -lt $NetTimeout) {
    $r = Test-NetConnection -ComputerName 8.8.8.8 -Port 53 -InformationLevel Quiet -WarningAction SilentlyContinue
    if ($r) { $connected = $true; break }
    Start-Sleep -Seconds $NetInterval
    $elapsed += $NetInterval
}
if ($connected) {
    Log "Network reachable after ${elapsed}s"
} else {
    Log "Network timeout after ${elapsed}s, proceeding anyway"
}

# 2. 等 NAC 准入检查完成
Log "Waiting ${NacWait}s for NAC check..."
Start-Sleep -Seconds $NacWait

# 3. 停止服务
foreach ($svc in $Services) {
    $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
    if ($s) {
        Log "Stopping service $svc (status=$($s.Status))"
        Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 1
        $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if ($s.Status -eq "Running") {
            Log "WARN: service $svc still running, trying sc stop"
            sc.exe stop $svc 2>$null | Out-Null
            Start-Sleep -Seconds 1
        }
        $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if ($s.Status -eq "Running") {
            Log "ERROR: service $svc could not be stopped"
        } else {
            Log "OK: service $svc stopped"
        }
    }
}

# 4. 杀进程
Start-Sleep -Seconds 2
foreach ($proc in $Processes) {
    $p = Get-Process -Name $proc -ErrorAction SilentlyContinue
    if ($p) {
        Log "Killing process $proc"
        Stop-Process -Name $proc -Force -ErrorAction SilentlyContinue
    }
}

# 5. 验证
Start-Sleep -Seconds 2
$anyRunning = $false
foreach ($proc in $Processes) {
    if (Get-Process -Name $proc -ErrorAction SilentlyContinue) {
        Log "ERROR: $proc still running"
        $anyRunning = $true
    }
}
if (-not $anyRunning) {
    Log "OK: all 360 processes stopped"
}

Log "=== done ==="
