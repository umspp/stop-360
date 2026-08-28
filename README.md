# stop-360

企业环境中 360 安全卫士开机自启，通过 NAC 网络准入检查后即可停止。
本项目在每次开机联网后自动停止 360 进程，节省 CPU，下次开机照常自启。

支持 macOS 和 Windows。

## 原理

```
开机 → 360 自启（通过系统服务/LaunchDaemon）
     → 自动脚本开始等待联网
     → 联网后等待 60s（让 NAC 准入检查通过）
     → 停止 360 服务/进程
     → 本次开机周期内 360 不再运行
     → 下次开机 → 360 照常自启 → 循环
```

关键：停止 360 时不修改其启动类型（macOS 不加 `-w`，Windows 不改服务 StartupType），
所以下次开机 360 仍然正常启动。

## macOS 部署

```bash
sudo bash macos/install.sh
```

安装内容：
- 脚本复制到 `/usr/local/bin/stop-360daemon.sh`
- LaunchDaemon 安装到 `/Library/LaunchDaemons/com.local.stop-360daemon.plist`
- `~/.zshrc` 写入手动命令 `stop360`

验证：`cat /var/log/stop-360daemon.log`

卸载：
```bash
sudo launchctl unload /Library/LaunchDaemons/com.local.stop-360daemon.plist
sudo rm /Library/LaunchDaemons/com.local.stop-360daemon.plist
sudo rm /usr/local/bin/stop-360daemon.sh
# 删除 ~/.zshrc 中的 stop360 函数（手动编辑）
```

## Windows 部署

以管理员身份打开 PowerShell：
```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
\windows\install.ps1
```

安装内容：
- 脚本复制到 `C:\ProgramData\stop-360\stop-360.ps1`
- 创建计划任务 `stop-360`（开机自动运行，SYSTEM 权限）
- PowerShell Profile 写入手动命令 `stop360`

验证：`Get-Content C:\ProgramData\stop-360\stop-360.log`

卸载：
```powershell
Unregister-ScheduledTask -TaskName "stop-360" -Confirm:$false
Remove-Item "$env:ProgramData\stop-360" -Recurse -Force
# 删除 $PROFILE 中的 stop360 函数（手动编辑）
```

## 配置

两个平台的脚本顶部都有可配置项：

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `NAC_WAIT` | 60 | 联网后等待 NAC 检查的秒数，按实际网络环境调整 |
| `NET_TIMEOUT` | 600 | 最长等网时间，超时也尝试停止 |
| `NET_CHECK_INTERVAL` | 5 | 网络轮询间隔秒数 |

Windows 额外：
- `$Services` — 360 服务名列表，按实际版本增减
- `$Processes` — 360 进程名列表，按实际版本增减

## 回退机制

1. **脚本内**：unload/Stop-Service 失败 → kill/Stop-Process → kill -9 → 验证进程已死
2. **手动命令**：终端输入 `stop360`，一键执行同样的停止逻辑
3. **日志排查**：macOS `/var/log/stop-360daemon.log`，Windows `C:\ProgramData\stop-360\stop-360.log`

## Windows 注意事项

Windows 版 360 有内核级自保护（HIPS 驱动），可能导致：
- `Stop-Service` 无法停止服务
- `Stop-Process` 无法杀进程

如果日志报 `ERROR: xxx still running`，解决方案：
1. 在 360 客户端设置中关闭"自我保护"功能
2. 或改用 `sc config <服务名> start= demand`（设为手动启动），下次开机不自启
3. 检查 `$Services` 和 `$Processes` 列表是否匹配实际安装的 360 版本
   - 查看服务：`Get-Service | Where-Object {$_.DisplayName -like "*360*"}`
   - 查看进程：`Get-Process | Where-Object {$_.Name -like "*360*" -or $_.Name -like "*qihoo*"}`

## 文件结构

```
stop-360/
├── README.md
├── macos/
│   ├── stop-360daemon.sh              # 主脚本
│   ├── com.local.stop-360daemon.plist  # LaunchDaemon 配置
│   └── install.sh                      # 一键安装
└── windows/
    ├── stop-360.ps1                    # 主脚本
    └── install.ps1                    # 一键安装
```
