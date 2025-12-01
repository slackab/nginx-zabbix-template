#!/bin/bash

# 快速稳定性测试脚本
# 专门测试 api.cursor.com 的连接稳定性

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

URL="https://api.cursor.com/"
TEST_COUNT=10

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Cursor API 连接稳定性测试${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "测试地址: $URL"
echo "测试次数: $TEST_COUNT"
echo ""

success=0
fail=0
reset=0
timeout=0
total_time=0

for i in $(seq 1 $TEST_COUNT); do
    echo -n "[$i/$TEST_COUNT] "
    
    start_time=$(date +%s.%N)
    result=$(curl -s -w "\n%{http_code}\n%{time_total}" --max-time 10 --connect-timeout 5 "$URL" 2>&1)
    end_time=$(date +%s.%N)
    
    exit_code=$?
    http_code=$(echo "$result" | tail -2 | head -1)
    time_total=$(echo "$result" | tail -1)
    
    elapsed=$(echo "$end_time - $start_time" | bc)
    total_time=$(echo "$total_time + $elapsed" | bc)
    
    if [ $exit_code -eq 0 ] && [ -n "$http_code" ] && [ "$http_code" -ge 200 ] && [ "$http_code" -lt 400 ]; then
        printf "${GREEN}✓ 成功${NC} (HTTP $http_code, %.3fs)\n" "$elapsed"
        ((success++))
    elif [ $exit_code -eq 35 ]; then
        echo -e "${RED}✗ 连接被重置 (Connection reset by peer)${NC}"
        ((reset++))
        ((fail++))
    elif [ $exit_code -eq 28 ]; then
        echo -e "${RED}✗ 超时 (>10s)${NC}"
        ((timeout++))
        ((fail++))
    elif [ $exit_code -eq 7 ]; then
        echo -e "${RED}✗ 无法连接${NC}"
        ((fail++))
    else
        echo -e "${RED}✗ 失败 (退出代码: $exit_code)${NC}"
        ((fail++))
    fi
    
    sleep 0.3
done

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}测试结果统计${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

success_rate=$((success * 100 / TEST_COUNT))
avg_time=$(echo "scale=3; $total_time / $TEST_COUNT" | bc)

echo "总测试次数: $TEST_COUNT"
echo -e "成功: ${GREEN}$success${NC} 次"
echo -e "失败: ${RED}$fail${NC} 次"

if [ $reset -gt 0 ]; then
    echo -e "  其中连接重置: ${RED}$reset${NC} 次"
fi
if [ $timeout -gt 0 ]; then
    echo -e "  其中超时: ${RED}$timeout${NC} 次"
fi

echo ""
echo "成功率: $success_rate%"
echo "平均响应时间: ${avg_time}s"

echo ""
if [ $success_rate -ge 90 ]; then
    echo -e "${GREEN}✓ 连接稳定性良好${NC}"
elif [ $success_rate -ge 70 ]; then
    echo -e "${YELLOW}⚠ 连接稳定性一般，可能出现间歇性失败${NC}"
elif [ $success_rate -ge 50 ]; then
    echo -e "${YELLOW}⚠ 连接不稳定，频繁失败${NC}"
else
    echo -e "${RED}✗ 连接非常不稳定，大部分请求失败${NC}"
fi

echo ""
if [ $reset -gt 0 ] || [ $timeout -gt 0 ]; then
    echo -e "${YELLOW}建议：${NC}"
    if [ $reset -gt 0 ]; then
        echo "  - 连接重置可能是 VPN 不稳定或防火墙阻断"
        echo "  - 尝试更换 VPN 节点"
    fi
    if [ $timeout -gt 0 ]; then
        echo "  - 超时可能是网络延迟过高"
        echo "  - 检查网络质量或更换网络环境"
    fi
fi

echo ""
