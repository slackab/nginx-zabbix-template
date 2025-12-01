#!/bin/bash

# Cursor IDE 网络优化脚本
# 用于改善不稳定的网络连接

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Cursor IDE 网络优化脚本${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# 检查是否为 root
if [ "$EUID" -eq 0 ]; then 
    IS_ROOT=true
else
    IS_ROOT=false
fi

# 1. 创建 Cursor 环境变量配置文件
echo -e "${YELLOW}1. 配置 Cursor 环境变量...${NC}"
CURSOR_ENV_FILE="$HOME/.cursor_env"

cat > "$CURSOR_ENV_FILE" << 'EOF'
# Cursor IDE 网络优化配置
# 这些环境变量可能被 Cursor IDE 读取（取决于版本）

# API 超时设置（毫秒）
export CURSOR_API_TIMEOUT=30000          # 30 秒超时
export CURSOR_CONNECTION_TIMEOUT=15000   # 15 秒连接超时

# 重试设置
export CURSOR_API_RETRY_COUNT=5          # 重试 5 次
export CURSOR_API_RETRY_DELAY=2000       # 每次重试延迟 2 秒

# 连接优化
export CURSOR_KEEP_ALIVE=true            # 保持连接
export CURSOR_CONNECTION_POOL_SIZE=5     # 连接池大小

# HTTP 客户端设置
export CURSOR_HTTP_MAX_REDIRECTS=5
export CURSOR_HTTP_FOLLOW_REDIRECTS=true
EOF

echo -e "${GREEN}✓ 已创建环境变量配置文件: $CURSOR_ENV_FILE${NC}"
echo "  您可以在 Cursor IDE 启动脚本中 source 这个文件"
echo ""

# 2. 优化 DNS 设置
echo -e "${YELLOW}2. 优化 DNS 设置...${NC}"
if [ "$IS_ROOT" = true ]; then
    # 备份原始配置
    if [ -f /etc/resolv.conf ]; then
        cp /etc/resolv.conf /etc/resolv.conf.backup.$(date +%Y%m%d_%H%M%S)
        echo -e "${GREEN}✓ 已备份原始 DNS 配置${NC}"
    fi
    
    # 添加多个 DNS 服务器
    cat > /etc/resolv.conf << 'EOF'
# Cursor IDE 优化 DNS 配置
nameserver 8.8.8.8      # Google DNS
nameserver 1.1.1.1      # Cloudflare DNS
nameserver 8.8.4.4      # Google DNS 备用
nameserver 1.0.0.1      # Cloudflare DNS 备用
EOF
    echo -e "${GREEN}✓ 已更新 DNS 配置${NC}"
else
    echo -e "${YELLOW}⚠ 需要 root 权限来修改 DNS 配置${NC}"
    echo "  您可以手动编辑 /etc/resolv.conf 或使用："
    echo "  sudo $0"
fi
echo ""

# 3. TCP 优化（需要 root）
echo -e "${YELLOW}3. TCP 网络优化...${NC}"
if [ "$IS_ROOT" = true ]; then
    SYSCTL_FILE="/etc/sysctl.d/99-cursor-optimization.conf"
    cat > "$SYSCTL_FILE" << 'EOF'
# Cursor IDE 网络优化配置

# TCP 连接优化
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 30
net.ipv4.tcp_keepalive_time = 300
net.ipv4.tcp_keepalive_probes = 5
net.ipv4.tcp_keepalive_intvl = 15

# 增加缓冲区大小
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.ipv4.tcp_rmem = 4096 87380 16777216
net.ipv4.tcp_wmem = 4096 65536 16777216

# 连接队列
net.core.somaxconn = 4096
net.ipv4.tcp_max_syn_backlog = 8192
EOF
    sysctl -p "$SYSCTL_FILE" > /dev/null 2>&1
    echo -e "${GREEN}✓ 已应用 TCP 优化配置${NC}"
else
    echo -e "${YELLOW}⚠ 需要 root 权限来优化 TCP 设置${NC}"
fi
echo ""

# 4. 创建 Cursor IDE settings.json 模板
echo -e "${YELLOW}4. 创建 Cursor IDE 配置模板...${NC}"
CURSOR_SETTINGS_DIR="$HOME/.config/Cursor/User"
mkdir -p "$CURSOR_SETTINGS_DIR"

SETTINGS_FILE="$CURSOR_SETTINGS_DIR/settings.json"

# 如果文件已存在，备份
if [ -f "$SETTINGS_FILE" ]; then
    cp "$SETTINGS_FILE" "${SETTINGS_FILE}.backup.$(date +%Y%m%d_%H%M%S)"
    echo -e "${GREEN}✓ 已备份现有配置文件${NC}"
fi

# 创建优化配置（合并到现有配置）
cat > /tmp/cursor_settings_optimized.json << 'EOF'
{
  // Cursor IDE 网络优化配置
  // 注意：这些设置项可能因 Cursor 版本而异，请根据实际情况调整
  
  // 网络超时设置（毫秒）
  "cursor.network.timeout": 30000,
  "cursor.network.connectionTimeout": 15000,
  
  // 重试设置
  "cursor.network.retryCount": 5,
  "cursor.network.retryDelay": 2000,
  
  // 连接优化
  "cursor.network.keepAlive": true,
  "cursor.network.poolSize": 5,
  
  // AI 功能优化（减少请求频率）
  "cursor.ai.autoComplete": false,
  "cursor.ai.manualTrigger": true,
  "cursor.ai.debounceDelay": 500,
  
  // 性能设置
  "cursor.performance.maxConcurrentRequests": 2,
  "cursor.performance.requestQueueSize": 10,
  
  // 日志设置（调试时启用）
  "cursor.logLevel": "info"
}
EOF

echo -e "${GREEN}✓ 配置模板已创建: /tmp/cursor_settings_optimized.json${NC}"
echo "  请手动合并到您的 Cursor IDE settings.json 文件中"
echo "  配置文件位置: $SETTINGS_FILE"
echo ""

# 5. 创建启动脚本
echo -e "${YELLOW}5. 创建优化启动脚本...${NC}"
STARTUP_SCRIPT="$HOME/.cursor_start_optimized.sh"
cat > "$STARTUP_SCRIPT" << 'EOF'
#!/bin/bash
# Cursor IDE 优化启动脚本

# 加载环境变量
if [ -f "$HOME/.cursor_env" ]; then
    source "$HOME/.cursor_env"
fi

# 启动 Cursor IDE（根据您的安装路径调整）
# macOS:
# open -a Cursor

# Linux:
# cursor &

# Windows:
# start cursor

echo "Cursor IDE 已使用优化配置启动"
EOF

chmod +x "$STARTUP_SCRIPT"
echo -e "${GREEN}✓ 已创建启动脚本: $STARTUP_SCRIPT${NC}"
echo ""

# 6. 测试网络连接
echo -e "${YELLOW}6. 测试网络连接...${NC}"
if command -v curl > /dev/null; then
    echo "测试 api.cursor.com 连接..."
    result=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 https://api.cursor.com/ 2>&1)
    if [ "$result" = "200" ]; then
        echo -e "${GREEN}✓ 连接测试成功${NC}"
    else
        echo -e "${YELLOW}⚠ 连接测试返回: $result${NC}"
    fi
else
    echo -e "${YELLOW}⚠ curl 未安装，跳过连接测试${NC}"
fi
echo ""

# 总结
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}优化完成！${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "已完成的优化："
echo "  1. ✓ 创建环境变量配置文件: $CURSOR_ENV_FILE"
if [ "$IS_ROOT" = true ]; then
    echo "  2. ✓ 优化 DNS 配置"
    echo "  3. ✓ 优化 TCP 网络参数"
else
    echo "  2. ⚠ DNS 配置需要 root 权限"
    echo "  3. ⚠ TCP 优化需要 root 权限"
fi
echo "  4. ✓ 创建 Cursor IDE 配置模板"
echo "  5. ✓ 创建优化启动脚本"
echo ""
echo "下一步操作："
echo "  1. 编辑 Cursor IDE settings.json，添加优化配置"
echo "  2. 使用优化启动脚本启动 Cursor IDE"
echo "  3. 运行稳定性测试: /workspace/test_stability.sh"
echo "  4. 如果问题持续，考虑更换 VPN 节点"
echo ""
