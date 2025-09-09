#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-09 12:52:00
# @Description: OpenVPN内网访问修复脚本
# @功能: 修复OpenVPN拨号后只能访问本机SSH，无法访问其他内网资源的问题
###

# 基础设置
set -e

# 简洁输出函数
info() { echo -e "\e[34m[INFO]\e[0m $1"; }
warn() { echo -e "\e[33m[WARN]\e[0m $1"; }
error() { echo -e "\e[31m[ERROR]\e[0m $1" >&2; }
success() { echo -e "\e[32m[SUCCESS]\e[0m $1"; }

# 检查是否为root权限
check_root() {
    if [ $(id -u) -ne 0 ]; then
        error "此脚本必须以root权限运行"
        exit 1
    fi
}

# 备份当前配置
backup_config() {
    info "备份当前OpenVPN配置..."
    
    if [ -f /etc/openvpn/server.conf ]; then
        cp /etc/openvpn/server.conf /etc/openvpn/server.conf.backup.$(date +%Y%m%d_%H%M%S)
        success "已备份server.conf"
    fi
    
    # 备份当前iptables规则
    iptables-save > /tmp/iptables_backup_$(date +%Y%m%d_%H%M%S).rules
    success "已备份iptables规则到 /tmp/"
}

# 修复OpenVPN服务器配置
fix_openvpn_config() {
    info "修复OpenVPN服务器配置..."
    
    if [ ! -f /etc/openvpn/server.conf ]; then
        error "未找到OpenVPN配置文件 /etc/openvpn/server.conf"
        exit 1
    fi
    
    # 启用默认路由推送
    if grep -q "^# push \"redirect-gateway def1\"" /etc/openvpn/server.conf; then
        sed -i 's/^# push "redirect-gateway def1"/push "redirect-gateway def1"/' /etc/openvpn/server.conf
        success "已启用默认路由推送"
    elif ! grep -q "push \"redirect-gateway def1\"" /etc/openvpn/server.conf; then
        # 在DNS配置后添加默认路由推送
        sed -i '/push "dhcp-option DNS/a\
\
# 下发路由配置\
push "redirect-gateway def1"  # 下发默认路由，所有流量走VPN' /etc/openvpn/server.conf
        success "已添加默认路由推送配置"
    else
        info "默认路由推送已启用"
    fi
    
    # 清理可能存在的特定路由推送（简化配置）
    sed -i '/push "route 192\.168\./d' /etc/openvpn/server.conf
    sed -i '/push "route 172\.16\./d' /etc/openvpn/server.conf
    sed -i '/push "route 10\./d' /etc/openvpn/server.conf
}

# 配置网络转发和防火墙
fix_network_config() {
    info "配置网络转发和防火墙规则..."
    
    # 启用IP转发
    echo 1 > /proc/sys/net/ipv4/ip_forward
    
    # 永久启用IP转发
    if ! grep -q "net.ipv4.ip_forward=1" /etc/sysctl.conf; then
        echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
        success "已添加IP转发配置到sysctl.conf"
    else
        info "IP转发配置已存在"
    fi
    
    # 添加通用MASQUERADE规则（简化配置）
    if ! iptables -t nat -C POSTROUTING -j MASQUERADE 2>/dev/null; then
        iptables -t nat -I POSTROUTING -j MASQUERADE
        success "已添加MASQUERADE防火墙规则"
    else
        info "MASQUERADE规则已存在，跳过添加"
    fi
    
    # 保存iptables规则
    if command -v iptables-save &> /dev/null; then
        if [ -d /etc/sysconfig ]; then
            iptables-save > /etc/sysconfig/iptables
        elif [ -d /etc/iptables ]; then
            iptables-save > /etc/iptables/rules.v4
        fi
        success "已保存iptables规则"
    fi
}

# 重启OpenVPN服务
restart_openvpn() {
    info "重启OpenVPN服务..."
    
    if command -v systemctl &> /dev/null; then
        systemctl restart openvpn@server
        systemctl status openvpn@server --no-pager
    else
        service openvpn restart
    fi
    
    success "OpenVPN服务已重启"
}

# 显示当前网络配置
show_network_status() {
    echo
    success "=== 网络配置状态 ==="
    echo
    
    info "IP转发状态:"
    echo "  $(cat /proc/sys/net/ipv4/ip_forward) (1=启用, 0=禁用)"
    echo
    
    info "当前iptables FORWARD规则:"
    iptables -L FORWARD -n --line-numbers | head -10
    echo
    
    info "当前iptables NAT规则:"
    iptables -t nat -L POSTROUTING -n --line-numbers | head -10
    echo
    
    info "OpenVPN服务状态:"
    if command -v systemctl &> /dev/null; then
        systemctl is-active openvpn@server || echo "服务未运行"
    else
        pgrep openvpn > /dev/null && echo "active" || echo "inactive"
    fi
    echo
    
    info "OpenVPN路由推送配置:"
    grep -n "push.*route" /etc/openvpn/server.conf || echo "未找到路由推送配置"
    echo
}

# 提供测试建议
show_test_suggestions() {
    echo
    success "=== 测试建议 ==="
    echo
    info "1. 重新连接OpenVPN客户端"
    echo "   - 断开当前VPN连接"
    echo "   - 重新连接VPN"
    echo
    info "2. 测试内网连接"
    echo "   - ping 内网其他主机IP"
    echo "   - ssh 连接内网其他主机"
    echo "   - 访问内网web服务"
    echo
    info "3. 查看客户端路由表"
    echo "   Windows: route print"
    echo "   Linux/Mac: ip route 或 route -n"
    echo
    info "4. 如果仍有问题，检查:"
    echo "   - 目标主机防火墙设置"
    echo "   - 目标主机是否允许来自10.8.0.0/24网段的连接"
    echo "   - 网络设备(交换机/路由器)是否有访问限制"
    echo
}

# 主函数
main() {
    info "开始修复OpenVPN内网访问问题..."
    echo
    
    check_root
    backup_config
    fix_openvpn_config
    fix_network_config
    restart_openvpn
    show_network_status
    show_test_suggestions
    
    echo
    success "=== 修复完成 ==="
    echo "现在请重新连接OpenVPN客户端并测试内网访问"
}

# 执行主函数
main "$@"
