#!/bin/bash
# install.sh — macOS 一键安装，需 sudo 执行
# 用法: sudo bash macos/install.sh
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"

echo "[1/4] 复制脚本到 /usr/local/bin/"
cp "$DIR/stop-360daemon.sh" /usr/local/bin/stop-360daemon.sh
chmod 755 /usr/local/bin/stop-360daemon.sh
chown root:wheel /usr/local/bin/stop-360daemon.sh

echo "[2/4] 复制 LaunchDaemon plist"
cp "$DIR/com.local.stop-360daemon.plist" /Library/LaunchDaemons/com.local.stop-360daemon.plist
chown root:wheel /Library/LaunchDaemons/com.local.stop-360daemon.plist

echo "[3/4] 加载 LaunchDaemon"
launchctl unload /Library/LaunchDaemons/com.local.stop-360daemon.plist 2>/dev/null || true
launchctl load /Library/LaunchDaemons/com.local.stop-360daemon.plist

echo "[4/4] 写入手动回退命令 stop360 到 ~/.zshrc"
ZSHRC="${HOME}/.zshrc"
if ! grep -q "stop360()" "$ZSHRC" 2>/dev/null; then
    cat >> "$ZSHRC" << 'FUNC'

# 手动回退：一键杀 360SafeDaemon（自动方案失效时用）
stop360() {
    sudo launchctl unload /Library/LaunchDaemons/com.qihoo.360safe.daemon.plist 2>/dev/null
    sudo launchctl bootout system/com.qihoo.360safe.daemon 2>/dev/null
    sudo killall 360SafeDaemon 2>/dev/null
    sleep 1
    if pgrep -x 360SafeDaemon >/dev/null 2>&1; then
        sudo pkill -9 -x 360SafeDaemon 2>/dev/null
    fi
    if pgrep -x 360SafeDaemon >/dev/null 2>&1; then
        echo "ERROR: 360SafeDaemon still running"
    else
        echo "360SafeDaemon stopped"
    fi
}
FUNC
    echo "  已写入 ~/.zshrc，新终端中输入 stop360 即可手动执行"
else
    echo "  ~/.zshrc 中已有 stop360 函数，跳过"
fi

echo ""
echo "安装完成。下次开机后 360SafeDaemon 将在联网后自动停止。"
echo "日志: /var/log/stop-360daemon.log"
echo "手动停止: 新终端输入 stop360"
