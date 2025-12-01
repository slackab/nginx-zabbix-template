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
    local test_count=${3:-1}  # 默认测试 1 次
    
    echo -n "测试 $description ($url)... "
    
    # DNS 解析测试
    hostname=$(echo $url | sed -E 's|https?://||' | sed -E 's|/.*||')
    if ! host "$hostname" > /dev/null 2>&1 && ! nslookup "$hostname" > /dev/null 2>&1; then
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
    elif [ $exit_code -eq 35 ]; then
        echo -e "${RED}✗ 连接被重置 (Connection reset by peer)${NC}"
    else
        echo -e "${RED}✗ 连接失败 (退出代码: $exit_code)${NC}"
    fi
    
    return $exit_code
}

# 稳定性测试函数（多次测试）
test_stability() {
    local url=$1
    local description=$2
    local count=${3:-5}
    
    echo "稳定性测试: $description ($url) - 测试 $count 次"
    echo "----------------------------------------"
    
    local success=0
    local fail=0
    local reset=0
    local timeout=0
    
    for i in $(seq 1 $count); do
        echo -n "  第 $i 次: "
        
        # 使用 curl 测试，捕获详细错误
        result=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 --connect-timeout 5 "$url" 2>&1)
        exit_code=$?
        
        if [ $exit_code -eq 0 ]; then
            http_code=$(echo "$result" | tail -1)
            if [ "$http_code" -ge 200 ] && [ "$http_code" -lt 400 ]; then
                echo -e "${GREEN}✓ 成功 (HTTP $http_code)${NC}"
                ((success++))
            else
                echo -e "${YELLOW}⚠ HTTP $http_code${NC}"
                ((fail++))
            fi
        elif [ $exit_code -eq 35 ]; then
            echo -e "${RED}✗ 连接被重置${NC}"
            ((reset++))
            ((fail++))
        elif [ $exit_code -eq 28 ]; then
            echo -e "${RED}✗ 超时${NC}"
            ((timeout++))
            ((fail++))
        else
            echo -e "${RED}✗ 失败 (退出代码: $exit_code)${NC}"
            ((fail++))
        fi
        
        # 短暂延迟，避免过于频繁
        sleep 0.5
    done
    
    echo ""
    echo "  统计: 成功 $success/$count, 失败 $fail/$count"
    if [ $reset -gt 0 ]; then
        echo -e "  ${RED}  连接重置: $reset 次${NC}"
    fi
    if [ $timeout -gt 0 ]; then
        echo -e "  ${RED}  超时: $timeout 次${NC}"
    fi
    
    local success_rate=$((success * 100 / count))
    if [ $success_rate -ge 80 ]; then
        echo -e "  ${GREEN}  成功率: ${success_rate}% (良好)${NC}"
    elif [ $success_rate -ge 50 ]; then
        echo -e "  ${YELLOW}  成功率: ${success_rate}% (不稳定)${NC}"
    else
        echo -e "  ${RED}  成功率: ${success_rate}% (很差)${NC}"
    fi
    echo ""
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

echo "6. 连接稳定性测试（重要）："
echo "----------------------------------------"
echo "注意：如果连接不稳定，会导致 IDE 间歇性失败"
echo ""
read -p "是否进行稳定性测试？(y/n，默认 n): " -t 5 do_stability
do_stability=${do_stability:-n}

if [ "$do_stability" = "y" ] || [ "$do_stability" = "Y" ]; then
    echo ""
    echo "开始稳定性测试（每个地址测试 5 次）..."
    echo ""
    test_stability "https://api.cursor.com" "Cursor API" 5
    test_stability "https://www.cursor.com" "Cursor 官网" 3
fi
echo ""

echo "7. 检查 Cursor 进程和日志："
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
echo "如果连接不稳定（间歇性失败），可能的原因："
echo "1. VPN 连接不稳定或质量差"
echo "2. 网络延迟过高或丢包"
echo "3. 防火墙间歇性阻断连接"
echo "4. DNS 解析不稳定"
echo ""
echo "建议："
echo "1. 尝试更换 VPN 节点或服务器"
echo "2. 检查网络质量（ping、traceroute）"
echo "3. 尝试使用不同的 DNS 服务器"
echo "4. 检查是否有网络代理设置"
echo "=========================================="
