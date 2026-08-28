#!/bin/bash
# stop-360daemon.sh
# 开机后等待联网，等企业 NAC 准入检查通过，再卸载 360SafeDaemon 的 LaunchDaemon 并杀进程。
# 卸载时不加 -w，下次开机 360SafeDaemon 照常自启。
# 回退：先 unload（旧/新两种语法），再 kill，验证进程已死，失败则 kill -9。
LOG="/var/log/stop-360daemon.log"
DAEMON_PLIST="/Library/LaunchDaemons/com.qihoo.360safe.daemon.plist"
DAEMON_LABEL="com.qihoo.360safe.daemon"
DAEMON_PROCESS="360SafeDaemon"
NAC_WAIT=60
NET_CHECK_INTERVAL=5
NET_TIMEOUT=600
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOG"
}
is_running() {
    pgrep -x "$DAEMON_PROCESS" >/dev/null 2>&1
}
log "=== stop-360daemon started ==="
# 1. 等待联网
elapsed=0
while ! nc -z -w 3 8.8.8.8 53 2>/dev/null; do
    sleep "$NET_CHECK_INTERVAL"
    elapsed=$((elapsed + NET_CHECK_INTERVAL))
    if [ "$elapsed" -ge "$NET_TIMEOUT" ]; then
        log "Network timeout after ${elapsed}s, proceeding anyway"
        break
    fi
done
if [ "$elapsed" -lt "$NET_TIMEOUT" ]; then
    log "Network reachable after ${elapsed}s"
fi
# 2. 等 NAC 准入检查完成
log "Waiting ${NAC_WAIT}s for NAC check..."
sleep "$NAC_WAIT"
# 3. 卸载 LaunchDaemon（不加 -w，仅当前会话）
#    必须先 unload，否则 KeepAlive=true 会让 launchd 立即重启进程
if [ -f "$DAEMON_PLIST" ]; then
    launchctl unload "$DAEMON_PLIST" 2>/dev/null
    log "Unloaded $DAEMON_PLIST (exit=$?)"
    launchctl bootout "system/$DAEMON_LABEL" 2>/dev/null
    log "Bootout $DAEMON_LABEL (exit=$?)"
else
    log "WARN: $DAEMON_PLIST not found, trying bootout only"
    launchctl bootout "system/$DAEMON_LABEL" 2>/dev/null
    log "Bootout $DAEMON_LABEL (exit=$?)"
fi
# 4. 杀进程，验证已死，失败则 kill -9
if is_running; then
    killall "$DAEMON_PROCESS" 2>/dev/null
    log "Sent TERM to $DAEMON_PROCESS"
    sleep 2
fi
if is_running; then
    log "WARN: still alive after TERM, trying kill -9"
    pkill -9 -x "$DAEMON_PROCESS" 2>/dev/null
    sleep 1
fi
if is_running; then
    log "ERROR: $DAEMON_PROCESS still running after kill -9!"
else
    log "OK: $DAEMON_PROCESS is stopped"
fi
log "Stopping helper 360SafeDaemonHelper"
killall 360SafeDaemonHelper 2>/dev/null
log "=== done ==="
