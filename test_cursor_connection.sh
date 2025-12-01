#!/bin/bash

echo "=========================================="
echo "Cursor IDE 连接诊断脚本"
echo "=========================================="
echo ""

# 颜色定义
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 测试函数
test_connection() {
    local url=$1
    local description=$2
    
    echo -n "测试 $description ($url)... "
    
    # DNS 解析测试
    hostname=$(echo $url | sed -E 's|https?://||' | sed -E 's|/.*||')
    if ! host "$hostname" > /dev/null 2>&1; then
        echo -e "${RED}DNS 解析失败${NC}"
        return 1
    fi
    
    # HTTP 连接测试
    http_code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 --connect-timeout 5 "$url" 2>/dev/null)
    exit_code=$?
    
    if [ $exit_code -eq 0 ]; then
        if [ "$http_code" = "000" ]; then
            echo -e "${RED}连接超时${NC}"
        elif [ "$http_code" -ge 200 ] && [ "$http_code" -lt 400 ]; then
            echo -e "${GREEN}✓ 成功 (HTTP $http_code)${NC}"
        else
            echo -e "${YELLOW}⚠ 连接成功但返回错误 (HTTP $http_code)${NC}"
        fi
    elif [ $exit_code -eq 6 ]; then
        echo -e "${RED}✗ DNS 解析失败或无法连接${NC}"
    elif [ $exit_code -eq 7 ]; then
        echo -e "${RED}✗ 无法连接到服务器${NC}"
    elif [ $exit_code -eq 28 ]; then
        echo -e "${RED}✗ 连接超时${NC}"
    else
        echo -e "${RED}✗ 连接失败 (退出代码: $exit_code)${NC}"
    fi
    
    return $exit_code
}

echo "1. 测试主要 API 端点："
echo "----------------------------------------"
test_connection "https://api.cursor.com" "Cursor API"
test_connection "https://api.cursor.sh" "Cursor API (备用)"
test_connection "https://api2.cursor.com" "Cursor API 2"
test_connection "https://www.cursor.com" "Cursor 官网"
test_connection "https://cursor.com" "Cursor 主站"
echo ""

echo "2. 测试 Composer 相关端点："
echo "----------------------------------------"
test_connection "https://composer.cursor.com" "Composer 服务"
test_connection "https://composer-api.cursor.com" "Composer API"
test_connection "https://api.cursor.com/v1/composer" "Composer API v1"
test_connection "https://api.cursor.com/v1" "API v1"
echo ""

echo "3. 测试 WebSocket 端点（Composer 可能使用）："
echo "----------------------------------------"
test_connection "https://ws.cursor.com" "WebSocket 服务"
test_connection "wss://api.cursor.com" "WebSocket Secure"
echo ""

echo "4. 网络诊断信息："
echo "----------------------------------------"
echo "DNS 服务器配置："
cat /etc/resolv.conf 2>/dev/null | grep nameserver || echo "无法读取 DNS 配置"
echo ""

echo "当前网络接口："
ip addr show 2>/dev/null | grep -E "^[0-9]+:|inet " | head -6 || ifconfig 2>/dev/null | grep -E "^[a-z]|inet " | head -6
echo ""

echo "5. 测试外部连接（验证 VPN 是否工作）："
echo "----------------------------------------"
test_connection "https://www.google.com" "Google"
test_connection "https://www.youtube.com" "YouTube"
echo ""

echo "6. 检查 Cursor 进程和日志："
echo "----------------------------------------"
if pgrep -f "exec-daemon" > /dev/null; then
    echo -e "${GREEN}✓ Cursor exec-daemon 进程正在运行${NC}"
    if [ -f ~/.cursor.log ]; then
        echo "最近的日志（最后 10 行）："
        tail -10 ~/.cursor.log 2>/dev/null | sed 's/^/  /'
    fi
else
    echo -e "${RED}✗ Cursor exec-daemon 进程未运行${NC}"
fi
echo ""

echo "=========================================="
echo "诊断完成！"
echo ""
echo "如果看到红色标记的地址，这些可能是导致连接失败的原因。"
echo "请检查："
echo "1. VPN 是否正确配置了这些域名的路由"
echo "2. 防火墙是否阻止了这些连接"
echo "3. 代理设置是否正确"
echo "=========================================="
