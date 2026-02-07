# OpenClaw Gateway Monitor

一个用于监控 OpenClaw Gateway 服务的 Bash 脚本。自动检测 Gateway 进程状态，并在服务异常时自动重启。

## 功能特性

- ✅ **自动监控**：每30秒检查一次 Gateway 服务状态
- ✅ **自动重启**：当服务停止时自动尝试重启
- ✅ **多平台支持**：支持 macOS 和 Linux 系统
- ✅ **日志记录**：详细的运行日志记录
- ✅ **系统服务**：支持安装为系统服务（systemd/launchd）
- ✅ **防止重复运行**：通过锁文件机制防止多个实例同时运行

## 快速开始

### 1. 下载脚本

```bash
curl -O https://raw.githubusercontent.com/bingoup886/openclaw-gateway-monitor/main/gateway_monitor.sh
chmod +x gateway_monitor.sh
```

### 2. 运行监控

```bash
# 直接运行（前台运行）
./gateway_monitor.sh run

# 后台运行
nohup ./gateway_monitor.sh run > /dev/null 2>&1 &
```

### 3. 安装为系统服务

```bash
# 安装为系统服务（自动启动）
sudo ./gateway_monitor.sh install

# 查看服务状态
./gateway_monitor.sh status

# 查看日志
./gateway_monitor.sh log
```

## 命令说明

| 命令 | 说明 |
|------|------|
| `./gateway_monitor.sh run` | 运行监控循环（默认） |
| `./gateway_monitor.sh start` | 启动 Gateway 服务 |
| `./gateway_monitor.sh stop` | 停止 Gateway 服务 |
| `./gateway_monitor.sh status` | 检查 Gateway 服务状态 |
| `./gateway_monitor.sh install` | 安装为系统服务 |
| `./gateway_monitor.sh uninstall` | 卸载系统服务 |
| `./gateway_monitor.sh log` | 显示最新日志 |
| `./gateway_monitor.sh help` | 显示帮助信息 |

## 系统服务支持

### Linux (systemd)

安装后可通过 systemctl 管理：

```bash
# 查看服务状态
sudo systemctl status gateway-monitor

# 启动/停止/重启服务
sudo systemctl start gateway-monitor
sudo systemctl stop gateway-monitor
sudo systemctl restart gateway-monitor

# 查看日志
sudo journalctl -u gateway-monitor -f
```

### macOS (launchd)

安装后可通过 launchctl 管理：

```bash
# 查看服务状态
launchctl list | grep gateway.monitor

# 加载/卸载服务
launchctl load ~/Library/LaunchAgents/com.gateway.monitor.plist
launchctl unload ~/Library/LaunchAgents/com.gateway.monitor.plist
```

## 日志文件

默认日志位置：
- **Linux**: `/var/log/gateway_monitor.log`
- **macOS**: `~/Library/Logs/gateway_monitor.log` 或 `~/gateway_monitor.log`

## 配置说明

脚本开头的配置变量可根据需要修改：

```bash
# 日志文件路径
LOG_FILE="/var/log/gateway_monitor.log"

# Gateway 服务名称
GATEWAY_SERVICE_NAME="openclaw-cn gateway"

# Gateway 启动命令
GATEWAY_COMMAND="openclaw-cn gateway"
```

## 故障排除

### 1. 权限问题

如果遇到权限错误，请确保脚本有执行权限：

```bash
chmod +x gateway_monitor.sh
```

### 2. 服务无法启动

检查 OpenClaw Gateway 是否正确安装：

```bash
which openclaw-cn
openclaw-cn --version
```

### 3. 日志文件无法写入

如果无法在系统目录创建日志文件，脚本会自动使用用户目录：

```bash
# 检查当前使用的日志文件
tail -f ~/gateway_monitor.log
```

## 贡献

欢迎提交 Issue 和 Pull Request！

## 许可证

MIT License