#!/bin/bash

# ==============================================================================
# Gateway 服务监控脚本
# 功能：
# 1. 检测 Gateway 进程是否存在
# 2. 如果进程不存在则尝试重启
# 3. 记录日志
# 4. 支持作为系统服务运行
#
# 兼容 macOS 和 Linux 系统
# ==============================================================================

# 配置变量
SCRIPT_NAME=$(basename "$0")
LOG_FILE="/var/log/gateway_monitor.log"
LOCK_FILE="/tmp/gateway_monitor.lock"
GATEWAY_SERVICE_NAME="openclaw-cn gateway"
GATEWAY_COMMAND="openclaw-cn gateway"

# 日志函数
log_message() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] $SCRIPT_NAME: $message" | tee -a "$LOG_FILE"
}

# 检查操作系统类型
detect_os() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        echo "macos"
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        echo "linux"
    else
        echo "unknown"
    fi
}

# 检查 Gateway 进程是否运行
check_gateway_process() {
    # 尝试通过 systemctl 检查（Linux）
    if command -v systemctl >/dev/null 2>&1 && [ "$(detect_os)" = "linux" ]; then
        systemctl is-active --quiet "$GATEWAY_SERVICE_NAME" 2>/dev/null
        if [ $? -eq 0 ]; then
            return 0
        fi
    fi
    
    # 使用 ps 命令检查进程（通用方法）
    if pgrep -f "$GATEWAY_COMMAND" >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

# 启动 Gateway 服务
start_gateway() {
    log_message "正在启动 Gateway 服务..."
    
    local os_type=$(detect_os)
    
    case "$os_type" in
        "linux")
            # 尝试使用 systemctl
            if command -v systemctl >/dev/null 2>&1; then
                sudo systemctl start "$GATEWAY_SERVICE_NAME"
                if [ $? -eq 0 ]; then
                    log_message "Gateway 服务已通过 systemctl 启动"
                    return 0
                fi
            fi
            
            # 备用方法：直接执行命令
            nohup $GATEWAY_COMMAND start >/dev/null 2>&1 &
            if [ $? -eq 0 ]; then
                log_message "Gateway 服务已启动"
                return 0
            else
                log_message "错误：无法启动 Gateway 服务"
                return 1
            fi
            ;;
        "macos")
            # 在 macOS 上，我们使用 launchctl 或直接执行命令
            if command -v brew >/dev/null 2>&1; then
                # 检查是否有安装的服务
                if brew services list | grep -q "$GATEWAY_SERVICE_NAME"; then
                    brew services start "$GATEWAY_SERVICE_NAME"
                    if [ $? -eq 0 ]; then
                        log_message "Gateway 服务已通过 brew 服务启动"
                        return 0
                    fi
                fi
            fi
            
            # 备用方法：直接执行命令
            nohup $GATEWAY_COMMAND start >/dev/null 2>&1 &
            if [ $? -eq 0 ]; then
                log_message "Gateway 服务已启动"
                return 0
            else
                log_message "错误：无法启动 Gateway 服务"
                return 1
            fi
            ;;
        *)
            log_message "错误：不支持的操作系统类型"
            return 1
            ;;
    esac
}

# 停止 Gateway 服务
stop_gateway() {
    log_message "正在停止 Gateway 服务..."
    
    local os_type=$(detect_os)
    
    case "$os_type" in
        "linux")
            # 尝试使用 systemctl
            if command -v systemctl >/dev/null 2>&1; then
                sudo systemctl stop "$GATEWAY_SERVICE_NAME"
                if [ $? -eq 0 ]; then
                    log_message "Gateway 服务已通过 systemctl 停止"
                    return 0
                fi
            fi
            
            # 使用 pkill 停止进程
            pkill -f "$GATEWAY_COMMAND"
            sleep 2
            if ! check_gateway_process; then
                log_message "Gateway 服务已停止"
                return 0
            else
                log_message "警告：可能未能完全停止 Gateway 服务"
                return 1
            fi
            ;;
        "macos")
            # 尝试使用 brew services
            if command -v brew >/dev/null 2>&1; then
                if brew services list | grep -q "$GATEWAY_SERVICE_NAME"; then
                    brew services stop "$GATEWAY_SERVICE_NAME"
                    if [ $? -eq 0 ]; then
                        log_message "Gateway 服务已通过 brew 服务停止"
                        return 0
                    fi
                fi
            fi
            
            # 使用 pkill 停止进程
            pkill -f "$GATEWAY_COMMAND"
            sleep 2
            if ! check_gateway_process; then
                log_message "Gateway 服务已停止"
                return 0
            else
                log_message "警告：可能未能完全停止 Gateway 服务"
                return 1
            fi
            ;;
        *)
            log_message "错误：不支持的操作系统类型"
            return 1
            ;;
    esac
}

# 创建日志文件和目录
setup_logging() {
    # 创建日志目录（如果不存在）
    local log_dir=$(dirname "$LOG_FILE")
    if [ ! -d "$log_dir" ]; then
        # 尝试创建目录
        if ! sudo mkdir -p "$log_dir" 2>/dev/null; then
            # 如果没有权限创建在 /var/log，则创建在用户目录下
            LOG_FILE="$HOME/gateway_monitor.log"
            log_dir=$(dirname "$LOG_FILE")
            mkdir -p "$log_dir"
        fi
    fi
    
    # 确保日志文件存在
    touch "$LOG_FILE" 2>/dev/null || true
}

# 检查并获取锁
acquire_lock() {
    # 检查锁文件是否存在且有效
    if [ -f "$LOCK_FILE" ]; then
        local lock_pid=$(cat "$LOCK_FILE" 2>/dev/null)
        if [ -n "$lock_pid" ] && kill -0 "$lock_pid" 2>/dev/null; then
            # 另一个实例正在运行
            return 1
        else
            # 锁文件无效，删除它
            rm -f "$LOCK_FILE" 2>/dev/null
        fi
    fi
    
    # 创建新的锁文件
    echo $$ > "$LOCK_FILE"
    return 0
}

# 释放锁
release_lock() {
    if [ -f "$LOCK_FILE" ] && [ "$(cat $LOCK_FILE 2>/dev/null)" = "$$" ]; then
        rm -f "$LOCK_FILE" 2>/dev/null
    fi
}

# 主监控循环
monitor_loop() {
    log_message "开始监控 Gateway 服务..."
    
    while true; do
        # 检查进程状态
        if check_gateway_process; then
            log_message "Gateway 服务正在运行"
        else
            log_message "警告：Gateway 服务未运行，正在尝试重启..."
            
            # 尝试重启服务
            if start_gateway; then
                log_message "成功重启 Gateway 服务"
            else
                log_message "错误：重启 Gateway 服务失败"
            fi
        fi
        
        # 等待指定时间后再次检查
        sleep 30
    done
}

# 安装为系统服务
install_service() {
    local os_type=$(detect_os)
    
    case "$os_type" in
        "linux")
            # 创建 systemd 服务文件
            local service_file="/etc/systemd/system/gateway-monitor.service"
            sudo tee "$service_file" > /dev/null << EOF
[Unit]
Description=Gateway Monitor Service
After=network.target

[Service]
Type=simple
User=root
ExecStart=/bin/bash $0 run
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
            
            # 重新加载 systemd 并启用服务
            sudo systemctl daemon-reload
            sudo systemctl enable gateway-monitor.service
            sudo systemctl start gateway-monitor.service
            
            log_message "Gateway 监控服务已安装并启动"
            ;;
        "macos")
            # 创建 launchd plist 文件
            local plist_file="$HOME/Library/LaunchAgents/com.gateway.monitor.plist"
            cat > "$plist_file" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.gateway.monitor</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/bash</string>
        <string>$0</string>
        <string>run</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$HOME/gateway_monitor.log</string>
    <key>StandardErrorPath</key>
    <string>$HOME/gateway_monitor.log</string>
</dict>
</plist>
EOF
            
            # 加载服务
            launchctl load "$plist_file"
            
            log_message "Gateway 监控服务已安装并启动"
            ;;
        *)
            log_message "错误：不支持的操作系统类型，无法安装服务"
            return 1
            ;;
    esac
}

# 卸载系统服务
uninstall_service() {
    local os_type=$(detect_os)
    
    case "$os_type" in
        "linux")
            local service_file="/etc/systemd/system/gateway-monitor.service"
            sudo systemctl stop gateway-monitor.service
            sudo systemctl disable gateway-monitor.service
            sudo rm -f "$service_file"
            sudo systemctl daemon-reload
            
            log_message "Gateway 监控服务已卸载"
            ;;
        "macos")
            local plist_file="$HOME/Library/LaunchAgents/com.gateway.monitor.plist"
            launchctl unload "$plist_file"
            rm -f "$plist_file"
            
            log_message "Gateway 监控服务已卸载"
            ;;
        *)
            log_message "错误：不支持的操作系统类型，无法卸载服务"
            return 1
            ;;
    esac
}

# 显示帮助信息
show_help() {
    echo "用法: $SCRIPT_NAME [选项]"
    echo ""
    echo "选项:"
    echo "  run          - 运行监控循环（默认）"
    echo "  start        - 启动 Gateway 服务"
    echo "  stop         - 停止 Gateway 服务"
    echo "  status       - 检查 Gateway 服务状态"
    echo "  install      - 安装为系统服务"
    echo "  uninstall    - 卸载系统服务"
    echo "  log          - 显示最新日志"
    echo "  help         - 显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $SCRIPT_NAME run        # 开始监控"
    echo "  $SCRIPT_NAME install    # 安装为系统服务"
    echo "  $SCRIPT_NAME status     # 检查服务状态"
}

# 检查 Gateway 服务状态
check_status() {
    if check_gateway_process; then
        echo "Gateway 服务正在运行"
        return 0
    else
        echo "Gateway 服务未运行"
        return 1
    fi
}

# 显示最新日志
show_log() {
    if [ -f "$LOG_FILE" ]; then
        tail -n 20 "$LOG_FILE"
    else
        echo "日志文件不存在: $LOG_FILE"
    fi
}

# 主函数
main() {
    setup_logging
    
    # 根据参数执行不同操作
    case "${1:-run}" in
        "run")
            if acquire_lock; then
                trap release_lock EXIT
                monitor_loop
            else
                echo "错误：另一个实例正在运行"
                exit 1
            fi
            ;;
        "start")
            start_gateway
            ;;
        "stop")
            stop_gateway
            ;;
        "status")
            check_status
            ;;
        "install")
            install_service
            ;;
        "uninstall")
            uninstall_service
            ;;
        "log")
            show_log
            ;;
        "help"|"-h"|"--help")
            show_help
            ;;
        *)
            echo "未知选项: $1"
            show_help
            exit 1
            ;;
    esac
}

# 执行主函数
main "$@"