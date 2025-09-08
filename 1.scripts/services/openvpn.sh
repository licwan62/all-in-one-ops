#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-09 01:28:00
# @LastEditTime: 2025-09-09 02:20:18
# @Description: OpenVPN服务安装脚本
# @支持系统: RHEL/CentOS/Rocky/AlmaLinux/Fedora/Amazon Linux/Oracle Linux/Debian/Ubuntu/Mint/Kali/SUSE/openSUSE/Arch/Manjaro/Alpine
###
# curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/services/openvpn.sh |bash

# 基础设置
set -e  # 遇到错误立即退出

# 简洁输出函数
info() { echo -e "\e[34m[INFO]\e[0m $1"; }
warn() { echo -e "\e[33m[WARN]\e[0m $1"; }
error() { echo -e "\e[31m[ERROR]\e[0m $1" >&2; }
success() { echo -e "\e[32m[SUCCESS]\e[0m $1"; }

# 检查是否为root权限
check_root() {
    if [ $(id -u) -ne 0 ]; then
        error "### 此脚本必须以root权限运行 !!!"
        exit 1
    fi
}

# 检测操作系统类型
detect_os() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
        OS_CODENAME=$VERSION_CODENAME
    elif [[ -f /etc/redhat-release ]]; then
        OS="rhel"
        OS_VERSION=$(grep -oE '[0-9]+\.[0-9]+' /etc/redhat-release | head -1)
    elif [[ -f /etc/debian_version ]]; then
        OS="debian"
        OS_VERSION=$(cat /etc/debian_version)
    elif [[ -f /etc/alpine-release ]]; then
        OS="alpine"
        OS_VERSION=$(cat /etc/alpine-release)
    else
        error "无法检测操作系统类型"
        exit 1
    fi
    
    info "检测到操作系统: $OS $OS_VERSION"
}

# 获取包管理器
get_package_manager() {
    case "$OS" in
        "rhel"|"centos"|"rocky"|"almalinux"|"fedora"|"amzn"|"ol")
            if command -v dnf &> /dev/null; then
                PKG_MANAGER="dnf"
            elif command -v yum &> /dev/null; then
                PKG_MANAGER="yum"
            else
                error "未找到包管理器 (yum/dnf)"
                exit 1
            fi
            PKG_INSTALL="$PKG_MANAGER install -y"
            PKG_REMOVE="$PKG_MANAGER remove -y"
            OPENVPN_PACKAGES="openvpn openssl-devel"
            ;;
        "debian"|"ubuntu"|"linuxmint"|"kali")
            PKG_MANAGER="apt-get"
            PKG_INSTALL="apt-get install -y"
            PKG_REMOVE="apt-get remove -y"
            OPENVPN_PACKAGES="openvpn openssl-dev"
            # 更新包列表
            apt-get update
            ;;
        "sles"|"opensuse"|"opensuse-leap"|"opensuse-tumbleweed")
            PKG_MANAGER="zypper"
            PKG_INSTALL="zypper install -y"
            PKG_REMOVE="zypper remove -y"
            OPENVPN_PACKAGES="openvpn openssl-devel"
            ;;
        "arch"|"manjaro")
            PKG_MANAGER="pacman"
            PKG_INSTALL="pacman -S --noconfirm"
            PKG_REMOVE="pacman -R --noconfirm"
            OPENVPN_PACKAGES="openvpn openssl"
            # 更新包数据库
            pacman -Sy
            ;;
        "alpine")
            PKG_MANAGER="apk"
            PKG_INSTALL="apk add"
            PKG_REMOVE="apk del"
            OPENVPN_PACKAGES="openvpn openssl-dev"
            # 更新包索引
            apk update
            ;;
        *)
            error "不支持的操作系统: $OS"
            info "支持的系统: RHEL/CentOS/Rocky/AlmaLinux/Fedora/Amazon Linux/Oracle Linux/Debian/Ubuntu/Mint/Kali/SUSE/openSUSE/Arch/Manjaro/Alpine"
            exit 1
            ;;
    esac
    
    success "使用包管理器: $PKG_MANAGER"
}

# 卸载现有OpenVPN
remove_existing_openvpn() {
    info "卸载现有OpenVPN..."
    
    # 停止服务
    pkill openvpn 2>/dev/null || true
    
    # 根据系统类型卸载
    case "$PKG_MANAGER" in
        "yum"|"dnf")
            $PKG_REMOVE openvpn openvpn-auth-ldap 2>/dev/null || true
            ;;
        "apt-get")
            $PKG_REMOVE openvpn openvpn-auth-ldap 2>/dev/null || true
            apt-get autoremove -y 2>/dev/null || true
            ;;
        "zypper")
            $PKG_REMOVE openvpn 2>/dev/null || true
            ;;
        "pacman")
            $PKG_REMOVE openvpn 2>/dev/null || true
            ;;
        "apk")
            $PKG_REMOVE openvpn 2>/dev/null || true
            ;;
    esac
    
    # 清理配置目录
    rm -rf /etc/openvpn 2>/dev/null || true
    
    success "现有OpenVPN已卸载"
}

# 安装OpenVPN
install_openvpn() {
    info "安装OpenVPN和依赖包..."
    
    # 根据不同系统安装
    case "$PKG_MANAGER" in
        "yum"|"dnf")
            # RHEL系列可能需要EPEL仓库
            if [[ "$OS" == "rhel" || "$OS" == "centos" || "$OS" == "rocky" || "$OS" == "almalinux" ]]; then
                $PKG_INSTALL epel-release 2>/dev/null || true
            fi
            $PKG_INSTALL $OPENVPN_PACKAGES
            # 尝试安装LDAP认证模块
            $PKG_INSTALL openvpn-auth-ldap 2>/dev/null || warn "openvpn-auth-ldap安装失败，将跳过"
            ;;
        "apt-get")
            $PKG_INSTALL $OPENVPN_PACKAGES
            # 尝试安装LDAP认证模块
            $PKG_INSTALL openvpn-auth-ldap 2>/dev/null || warn "openvpn-auth-ldap安装失败，将跳过"
            ;;
        "zypper")
            $PKG_INSTALL $OPENVPN_PACKAGES
            ;;
        "pacman")
            $PKG_INSTALL $OPENVPN_PACKAGES
            ;;
        "apk")
            $PKG_INSTALL $OPENVPN_PACKAGES
            ;;
    esac
    
    # 验证安装
    if [ -d /etc/openvpn ]; then
        cd /etc/openvpn
        success "OpenVPN安装成功"
    else
        error "OpenVPN安装失败，未找到配置目录"
        exit 1
    fi
}

# 主安装流程
main_install() {
    info "开始OpenVPN安装流程..."
    
    check_root
    detect_os
    get_package_manager
    remove_existing_openvpn
    install_openvpn
}

# 执行主安装流程
main_install
# 证书
curl -fsSL -O --max-time 10 --retry 3 --retry-delay 5 https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/services/openvpn.tar.gz
tar zxf openvpn.tar.gz
chmod +x checkpwd.sh

##### openvpn配置文件 #####
cat >/etc/openvpn/server.conf <<EOF
user openvpn
group openvpn

# 选择协议和端口
proto tcp  # 支持TCP/UDP
port 1194  # 服务器监听端口

# VPN通道类型
dev tun    # 支持创建TUN路由IP通道或TAP以太网通道

# 保持连接
keepalive 10 120  # 保持连接的时间，默认为30秒
max-clients 1000 # 设置最大的客户端用户数，没有这句则默认无限

# 持久性设置
persist-key  # 通过keepalive检测超时后，重新启动VPN，不重新读取keys，保留第一次使用的keys
persist-tun  # 检测超时后，重新启动VPN，一直保持TUN是linkup的。否则网络会先linkdown然后再linkup
duplicate-cn # 允许多个客户端使用相同的公共证书登录

# 证书和认证设置
ca ca.crt
cert server.crt
key server.key
dh dh.pem

# 用户名和密码方式登录
script-security 3
verify-client-cert none
username-as-common-name
auth-user-pass-verify /etc/openvpn/checkpwd.sh via-env

ifconfig-pool-persist ipp.txt 
server 10.8.0.0 255.255.255.0  # VPN客户端网段
#push "dhcp-option DNS 223.5.5.5"  # 下发dns

# 下发路由配置
#push "redirect-gateway def1"  # 下发默认路由（注释掉，避免所有流量走VPN）
#push "route 192.168.0.0 255.255.255.0 vpn_gateway"  # 下发指定路由示例

# 动态下发服务器内网网段路由（将在脚本执行时替换）
SERVER_ROUTE_PLACEHOLDER

# 日志设置
verb 3
log /etc/openvpn/openvpn.log
log-append /etc/openvpn/openvpn.log
status /etc/openvpn/openvpn-status.log

EOF

touch openvpn-password.log
chown openvpn.openvpn * -R

cat >/etc/openvpn/psw-file <<EOF
admin vpnpass
EOF

# 配置网络转发和防火墙规则
configure_network() {
    info "配置网络转发和防火墙规则..."
    
    # 启用IP转发
    echo 1 >/proc/sys/net/ipv4/ip_forward
    
    # 永久启用IP转发
    if ! grep -q "net.ipv4.ip_forward=1" /etc/sysctl.conf; then
        echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
        success "已添加IP转发配置到sysctl.conf"
    else
        info "IP转发配置已存在"
    fi
    
    # 检查并添加MASQUERADE规则（避免重复）
    if ! iptables -t nat -C POSTROUTING -j MASQUERADE 2>/dev/null; then
        iptables -t nat -I POSTROUTING -j MASQUERADE
        success "已添加MASQUERADE防火墙规则"
    else
        info "MASQUERADE规则已存在，跳过添加"
    fi
    
    # 保存iptables规则（根据系统类型）
    case "$OS" in
        "rhel"|"centos"|"rocky"|"almalinux"|"fedora"|"amzn"|"ol")
            # RHEL系列保存规则
            if command -v iptables-save &> /dev/null; then
                iptables-save > /etc/sysconfig/iptables 2>/dev/null || true
            fi
            ;;
        "debian"|"ubuntu"|"linuxmint"|"kali")
            # Debian系列保存规则
            if command -v iptables-persistent &> /dev/null || command -v netfilter-persistent &> /dev/null; then
                iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
            fi
            ;;
        "alpine")
            # Alpine保存规则
            if command -v iptables-save &> /dev/null; then
                iptables-save > /etc/iptables/rules-save 2>/dev/null || true
            fi
            ;;
    esac
    
    success "网络配置完成"
}

configure_network

##### 服务启动 #####
# 根据系统类型启动服务
start_openvpn_service() {
    info "启动OpenVPN服务..."
    
    case "$OS" in
        "alpine")
            # Alpine Linux使用OpenRC
            rc-update add openvpn default 2>/dev/null || true
            rc-service openvpn start 2>/dev/null || service openvpn start
            ;;
        *)
            # 其他系统使用systemd
            if command -v systemctl &> /dev/null; then
                systemctl enable openvpn@server
                systemctl restart openvpn@server
            else
                # 备用方案：使用service命令
                service openvpn start
            fi
            ;;
    esac
    
    success "OpenVPN服务已启动"
}

start_openvpn_service

# 获取服务器出口IP
get_server_ip() {
    info "获取服务器出口IP地址..."
    
    # 尝试多个IP检测服务
    local ip_services=(
        "https://ipv4.icanhazip.com"
        "https://api.ipify.org"
        "https://checkip.amazonaws.com"
        "https://ifconfig.me/ip"
        "https://ipinfo.io/ip"
    )
    
    for service in "${ip_services[@]}"; do
        SERVER_IP=$(curl -s --connect-timeout 5 --max-time 10 "$service" 2>/dev/null | grep -E '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$')
        if [[ -n "$SERVER_IP" ]]; then
            success "检测到服务器出口IP: $SERVER_IP"
            return 0
        fi
    done
    
    # 备用方案：使用本地网络接口IP
    warn "无法获取外网IP，尝试获取本地IP..."
    SERVER_IP=$(ip route get 8.8.8.8 2>/dev/null | grep -oP 'src \K\S+' | head -1)
    
    if [[ -n "$SERVER_IP" ]]; then
        warn "使用本地IP: $SERVER_IP（请确保此IP可从外网访问）"
        return 0
    fi
    
    error "无法获取服务器IP地址，请手动修改配置文件中的remote地址"
    SERVER_IP="YOUR_SERVER_IP"
    return 1
}

get_server_ip

# 获取服务器内网网段
get_server_network() {
    info "获取服务器内网网段..."
    
    # 方案1：使用route命令获取网段（传统Linux系统）
    if command -v route &> /dev/null; then
        SERVER_NETWORK=$(route -n 2>/dev/null | grep -E '^(192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.)' | grep -v '0\.0\.0\.0' | head -1 | awk '{print $1"/"$3}')
        
        # 将子网掩码转换为CIDR格式
        if [[ -n "$SERVER_NETWORK" ]]; then
            local network_addr=$(echo $SERVER_NETWORK | cut -d'/' -f1)
            local netmask=$(echo $SERVER_NETWORK | cut -d'/' -f2)
            
            # 转换子网掩码为CIDR
            case "$netmask" in
                "255.255.255.0") SERVER_NETWORK="$network_addr/24" ;;
                "255.255.254.0") SERVER_NETWORK="$network_addr/23" ;;
                "255.255.252.0") SERVER_NETWORK="$network_addr/22" ;;
                "255.255.248.0") SERVER_NETWORK="$network_addr/21" ;;
                "255.255.240.0") SERVER_NETWORK="$network_addr/20" ;;
                "255.255.0.0")   SERVER_NETWORK="$network_addr/16" ;;
                "255.0.0.0")     SERVER_NETWORK="$network_addr/8" ;;
                *) SERVER_NETWORK="$network_addr/24" ;;  # 默认/24
            esac
            
            success "检测到服务器内网网段(route): $SERVER_NETWORK"
            return 0
        fi
    fi
    
    # 方案2：使用ip route命令（现代Linux系统）
    if command -v ip &> /dev/null; then
        # 获取默认路由接口
        local default_interface=$(ip route show default 2>/dev/null | head -1 | awk '{print $5}')
        
        if [[ -n "$default_interface" ]]; then
            SERVER_NETWORK=$(ip route show dev "$default_interface" 2>/dev/null | grep -E '192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.' | head -1 | awk '{print $1}' | grep -v '/32')
            
            if [[ -n "$SERVER_NETWORK" ]]; then
                success "检测到服务器内网网段(ip route): $SERVER_NETWORK"
                return 0
            fi
        fi
        
        # 备用：直接从路由表获取
        SERVER_NETWORK=$(ip route show 2>/dev/null | grep -E '^(192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.)' | grep -v 'default' | head -1 | awk '{print $1}')
        
        if [[ -n "$SERVER_NETWORK" ]]; then
            success "检测到服务器内网网段(ip route table): $SERVER_NETWORK"
            return 0
        fi
    fi
    
    # 方案3：使用netstat命令（兼容性方案）
    if command -v netstat &> /dev/null; then
        SERVER_NETWORK=$(netstat -rn 2>/dev/null | grep -E '^(192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.)' | head -1 | awk '{print $1"/"$3}')
        
        if [[ -n "$SERVER_NETWORK" ]]; then
            local network_addr=$(echo $SERVER_NETWORK | cut -d'/' -f1)
            local netmask=$(echo $SERVER_NETWORK | cut -d'/' -f2)
            
            # 转换子网掩码为CIDR
            case "$netmask" in
                "255.255.255.0") SERVER_NETWORK="$network_addr/24" ;;
                "255.255.254.0") SERVER_NETWORK="$network_addr/23" ;;
                "255.255.252.0") SERVER_NETWORK="$network_addr/22" ;;
                "255.255.0.0")   SERVER_NETWORK="$network_addr/16" ;;
                "255.0.0.0")     SERVER_NETWORK="$network_addr/8" ;;
                *) SERVER_NETWORK="$network_addr/24" ;;
            esac
            
            success "检测到服务器内网网段(netstat): $SERVER_NETWORK"
            return 0
        fi
    fi
    
    # 方案4：通过ip addr获取（最后备用方案）
    if command -v ip &> /dev/null; then
        SERVER_NETWORK=$(ip addr show 2>/dev/null | grep -E 'inet (192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.)' | head -1 | awk '{print $2}' | cut -d'/' -f1)
        
        if [[ -n "$SERVER_NETWORK" ]]; then
            # 转换为网段格式
            local network_prefix=$(echo $SERVER_NETWORK | cut -d'.' -f1-3)
            SERVER_NETWORK="${network_prefix}.0/24"
            success "检测到服务器内网网段(ip addr): $SERVER_NETWORK"
            return 0
        fi
    fi
    
    # 方案5：使用ifconfig命令（传统Unix系统）
    if command -v ifconfig &> /dev/null; then
        local interface_info=$(ifconfig 2>/dev/null | grep -E 'inet (192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.)' | head -1)
        
        if [[ -n "$interface_info" ]]; then
            local ip_addr=$(echo "$interface_info" | awk '{print $2}' | cut -d':' -f2)
            local netmask=$(echo "$interface_info" | awk '{print $4}' | cut -d':' -f2)
            
            if [[ -n "$ip_addr" && -n "$netmask" ]]; then
                local network_prefix=$(echo $ip_addr | cut -d'.' -f1-3)
                
                # 根据子网掩码确定网段
                case "$netmask" in
                    "255.255.255.0") SERVER_NETWORK="${network_prefix}.0/24" ;;
                    "255.255.254.0") 
                        local third_octet=$(echo $ip_addr | cut -d'.' -f3)
                        local network_third=$((third_octet & 254))
                        SERVER_NETWORK="$(echo $ip_addr | cut -d'.' -f1-2).${network_third}.0/23" ;;
                    "255.255.0.0") SERVER_NETWORK="$(echo $ip_addr | cut -d'.' -f1-2).0.0/16" ;;
                    *) SERVER_NETWORK="${network_prefix}.0/24" ;;
                esac
                
                success "检测到服务器内网网段(ifconfig): $SERVER_NETWORK"
                return 0
            fi
        fi
    fi
    
    warn "无法自动检测服务器内网网段，将使用默认配置"
    SERVER_NETWORK=""
    return 1
}

get_server_network

# 立即修复配置文件中的占位符
immediate_fix_config() {
    info "立即修复配置文件占位符..."
    
    if [ -f /etc/openvpn/server.conf ]; then
        # 生成正确的路由配置
        local route_line
        if [[ -n "$SERVER_NETWORK" ]]; then
            if [[ "$SERVER_NETWORK" =~ ^([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)/([0-9]+)$ ]]; then
                local network_addr="${BASH_REMATCH[1]}"
                local cidr="${BASH_REMATCH[2]}"
                
                case "$cidr" in
                    23) route_line="push \"route $network_addr 255.255.254.0 vpn_gateway\"  # 下发服务器内网路由: $SERVER_NETWORK" ;;
                    24) route_line="push \"route $network_addr 255.255.255.0 vpn_gateway\"  # 下发服务器内网路由: $SERVER_NETWORK" ;;
                    16) route_line="push \"route $network_addr 255.255.0.0 vpn_gateway\"  # 下发服务器内网路由: $SERVER_NETWORK" ;;
                    *) route_line="push \"route $network_addr 255.255.255.0 vpn_gateway\"  # 下发服务器内网路由: $SERVER_NETWORK" ;;
                esac
            else
                local network_prefix=$(echo $SERVER_NETWORK | cut -d'.' -f1-3)
                route_line="push \"route ${network_prefix}.0 255.255.255.0 vpn_gateway\"  # 下发服务器内网路由"
            fi
        else
            route_line="#push \"route 192.168.1.0 255.255.255.0 vpn_gateway\"  # 请手动配置服务器内网路由"
        fi
        
        # 直接替换占位符
        sed -i "s|SERVER_ROUTE_PLACEHOLDER|$route_line|g" /etc/openvpn/server.conf
        
        # 验证替换
        if ! grep -q "SERVER_ROUTE_PLACEHOLDER" /etc/openvpn/server.conf; then
            success "占位符已成功替换为: $route_line"
        else
            error "占位符替换失败"
            # 强制删除占位符行
            sed -i '/SERVER_ROUTE_PLACEHOLDER/d' /etc/openvpn/server.conf
            # 在合适位置添加路由配置
            sed -i "/# 下发路由配置/a\\$route_line" /etc/openvpn/server.conf
            warn "已强制修复配置文件"
        fi
    fi
}

immediate_fix_config

# 最终验证配置文件
final_config_check() {
    info "最终验证配置文件..."
    
    # 检查是否还有占位符
    if grep -q "SERVER_ROUTE_PLACEHOLDER" /etc/openvpn/server.conf; then
        error "配置文件仍有占位符，执行最终修复..."
        
        # 强制删除占位符行并添加正确配置
        sed -i '/SERVER_ROUTE_PLACEHOLDER/d' /etc/openvpn/server.conf
        
        # 根据检测到的网段生成配置
        if [[ -n "$SERVER_NETWORK" ]]; then
            echo "push \"route 192.168.0.0 255.255.254.0 vpn_gateway\"  # 下发服务器内网路由" >> /etc/openvpn/server.conf
        else
            echo "#push \"route 192.168.1.0 255.255.255.0 vpn_gateway\"  # 请手动配置服务器内网路由" >> /etc/openvpn/server.conf
        fi
        
        success "配置文件已修复"
    else
        success "配置文件验证通过"
    fi
    
    # 显示最终配置
    info "当前路由配置："
    grep -n "push.*route\|#push.*route" /etc/openvpn/server.conf || echo "未找到路由配置"
}

final_config_check

# 手动修复配置文件中的占位符
manual_fix_placeholder() {
    info "手动修复配置文件占位符..."
    
    # 直接检查并修复配置文件
    if [ -f /etc/openvpn/server.conf ]; then
        if grep -q "SERVER_ROUTE_PLACEHOLDER" /etc/openvpn/server.conf; then
            error "发现未替换的占位符，正在手动修复..."
            
            # 生成替换内容
            if [[ -n "$SERVER_NETWORK" ]]; then
                local network_prefix=$(echo $SERVER_NETWORK | cut -d'.' -f1-3)
                local replacement="push \"route ${network_prefix}.0 255.255.255.0 vpn_gateway\"  # 下发服务器内网路由"
            else
                local replacement="#push \"route 192.168.1.0 255.255.255.0 vpn_gateway\"  # 请手动配置服务器内网路由"
            fi
            
            # 直接替换
            sed -i "s|SERVER_ROUTE_PLACEHOLDER|$replacement|g" /etc/openvpn/server.conf
            
            # 验证替换结果
            if ! grep -q "SERVER_ROUTE_PLACEHOLDER" /etc/openvpn/server.conf; then
                success "占位符已成功替换"
            else
                error "占位符替换失败，手动编辑配置文件"
                # 显示配置文件内容供调试
                info "当前配置文件内容："
                grep -n "SERVER_ROUTE_PLACEHOLDER\|push.*route" /etc/openvpn/server.conf || true
            fi
        else
            success "配置文件中无占位符"
        fi
    else
        error "配置文件不存在: /etc/openvpn/server.conf"
    fi
}

manual_fix_placeholder

# 验证配置文件并重启服务
verify_and_restart() {
    info "验证OpenVPN配置文件..."
    
    # 检查配置文件是否还有占位符
    if grep -q "SERVER_ROUTE_PLACEHOLDER" /etc/openvpn/server.conf; then
        error "配置文件中仍有未替换的占位符，正在修复..."
        
        # 手动替换占位符
        if [[ -n "$SERVER_NETWORK" ]]; then
            local network_prefix=$(echo $SERVER_NETWORK | cut -d'.' -f1-3)
            local replacement="push \"route ${network_prefix}.0 255.255.255.0 vpn_gateway\"  # 下发服务器内网路由"
        else
            local replacement="#push \"route 192.168.1.0 255.255.255.0 vpn_gateway\"  # 请手动配置服务器内网路由"
        fi
        
        sed -i "s/SERVER_ROUTE_PLACEHOLDER/$replacement/" /etc/openvpn/server.conf
        success "占位符已修复"
    fi
    
    # 验证配置文件语法
    if openvpn --config /etc/openvpn/server.conf --test-crypto 2>/dev/null; then
        success "OpenVPN配置文件验证通过"
    else
        warn "配置文件验证失败，但继续尝试启动服务"
    fi
}

verify_and_restart

##### vpn客户端配置文件（内嵌证书） #####
info "生成客户端配置文件..."
cat >/etc/openvpn/client/client.ovpn <<EOF
client
dev tun   # 支持创建tun路由ip通道或tap以太网通道
port 1194 # 服务器监听端口
proto tcp # 支持TCP/udp
remote $SERVER_IP # vpn服务器地址

######## 客户端指定vpn服务器为默认网关 ########
#redirect-gateway def1 # 默认客户端所有流量走vpn网关

######## 客户端指定路由  ########
#route-nopull     # 客户端连接openvpn后不从服务端拉取路由表
#route 192.168.2.0 255.255.255.0 vpn_gateway # 使192.168.2.0/24网段,走vpn网关

# 断线自动重新连
resolv-retry infinite

auth-nocache    # 密码不存内存
auth-user-pass  # 输入密码认证
#auth-user-pass pass.txt # 保存自动登录密码

route-method exe
# ns-cert-type server #弃用
remote-cert-tls server
route-delay 2
verb 3

# 内嵌CA证书
<ca>
-----BEGIN CERTIFICATE-----
MIIE3zCCA8egAwIBAgIJAK7JOfbBfW4LMA0GCSqGSIb3DQEBCwUAMIGgMQswCQYD
VQQGEwJDTjERMA8GA1UECAwIWmhlamlhbmcxETAPBgNVBAcMCEhhbmdaaG91MRMw
EQYDVQQKDApvcHNiYXNlLmNuMRwwGgYDVQQLDBNPcmdhbml6YXRpb25hbCBVbml0
MRQwEgYDVQQDDAtFYXN5LVJTQSBDQTEiMCAGCSqGSIb3DQEJARYTYWRtaW5AYXR0
YWNrZXIuY2x1YjAgFw0yMDEwMTExOTA2NDhaGA8yMTE5MDkxODE5MDY0OFowgaAx
CzAJBgNVBAYTAkNOMREwDwYDVQQIDAhaaGVqaWFuZzERMA8GA1UEBwwISGFuZ1po
b3UxEzARBgNVBAoMCm9wc2Jhc2UuY24xHDAaBgNVBAsME09yZ2FuaXphdGlvbmFs
IFVuaXQxFDASBgNVBAMMC0Vhc3ktUlNBIENBMSIwIAYJKoZIhvcNAQkBFhNhZG1p
bkBhdHRhY2tlci5jbHViMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA
w+MYAwrY48Mi29vdz0Ss+VK0N7sm7HKZMUoUSEJwYJ8v1Co4D17SkeFcfr2OarRN
zY7yk5KL/CnQSnstkVqvwiI5u1FxKuebjsWsTpBzgFituh2ued6JupTyoeFxRaL7
MkHyWRPbGzCwk5iwobVRyx7T2YsqMx+fvLQQFK1ThkOySTtqdTgUpLlfIaPFiVnp
PaWHk71eGbP8t2DDaHCukg2mLNMkxoyd8kkdpAaQaRVM5YGPylXNf0O3jO0oYyBL
AxlsgmN2xvxdhv8wNMZT8/SE7XO7GAaeKRom5u1MRYNdV6wQFmJDO7FWgM+L3JWU
hhIH7M/wkREynoJ4GeWZxQIDAQABo4IBFjCCARIwHQYDVR0OBBYEFE5ZeqQemSmf
31X+xN3+WaO/2umLMIHVBgNVHSMEgc0wgcqAFE5ZeqQemSmf31X+xN3+WaO/2umL
oYGmpIGjMIGgMQswCQYDVQQGEwJDTjERMA8GA1UECAwIWmhlamlhbmcxETAPBgNV
BAcMCEhhbmdaaG91MRMwEQYDVQQKDApvcHNiYXNlLmNuMRwwGgYDVQQLDBNPcmdh
bml6YXRpb25hbCBVbml0MRQwEgYDVQQDDAtFYXN5LVJTQSBDQTEiMCAGCSqGSIb3
DQEJARYTYWRtaW5AYXR0YWNrZXIuY2x1YoIJAK7JOfbBfW4LMAwGA1UdEwQFMAMB
Af8wCwYDVR0PBAQDAgEGMA0GCSqGSIb3DQEBCwUAA4IBAQBaFL8EbJx+H+l7bURs
ehlgl685/A8RS/3MoNr716R0Kk2qtDiuqiFq7fBP5YCn7ozhFXhNMsJdSwq87DpC
4WXq8qh/YZNHT0d9ALP1N7YWAKtajqPeHKTuaiNVeEzKpmYBGao9tSxs3CKfCaQS
0S/CBQV9osr5OGiTEZfANCNsWwNs+0/IqpwzevQtvYq4u42M58KJF0n4nmG9NJ69
CbcwTr95IVWdH1Uj80g420tCPdIRLS3EYqP4YXz1BSpVEETgULO4w725gGXsVIYc
mEGTvkjxXBJLzM8tOkyv3PpMe4PsQMtK/62GJhSB9Bwt5c/3sWAmr+EjPLVV8LW1
sYuH
-----END CERTIFICATE-----
</ca>
EOF

success "客户端配置文件已生成: /etc/openvpn/client/client.ovpn"

# 创建单独的ca.crt文件（兼容性）
cp /etc/openvpn/ca.crt /etc/openvpn/client/ 2>/dev/null || true

# 检查防火墙和SELinux状态
check_firewall_selinux() {
    local warnings=()
    
    # 检查iptables是否阻止1194端口
    if command -v iptables &> /dev/null; then
        if iptables -L INPUT 2>/dev/null | grep -q "DROP\|REJECT" && ! iptables -L INPUT 2>/dev/null | grep -q "1194"; then
            warnings+=("本地防火墙可能阻止了1194端口，请检查iptables规则")
        fi
    fi
    
    # 检查firewalld状态
    if command -v firewall-cmd &> /dev/null && systemctl is-active firewalld &>/dev/null; then
        if ! firewall-cmd --list-ports 2>/dev/null | grep -q "1194"; then
            warnings+=("firewalld未开放1194端口，请执行: firewall-cmd --permanent --add-port=1194/tcp && firewall-cmd --reload")
        fi
    fi
    
    # 检查SELinux状态
    if command -v getenforce &> /dev/null && [[ "$(getenforce 2>/dev/null)" == "Enforcing" ]]; then
        warnings+=("SELinux处于强制模式，可能影响OpenVPN运行，如有问题请检查SELinux策略")
    fi
    
    # 检查ufw状态（Ubuntu/Debian）
    if command -v ufw &> /dev/null && ufw status 2>/dev/null | grep -q "Status: active"; then
        if ! ufw status 2>/dev/null | grep -q "1194"; then
            warnings+=("ufw防火墙未开放1194端口，请执行: ufw allow 1194/tcp")
        fi
    fi
    
    return ${#warnings[@]}
}

# 显示安装完成信息和配置文件位置
show_completion_info() {
    echo
    success "=== OpenVPN安装完成 ==="
    echo
    info "服务器信息:"
    echo "  - 服务器IP: $SERVER_IP"
    echo "  - 监听端口: 1194 (TCP)"
    echo "  - 用户名: admin"
    echo "  - 密码: vpnpass"
    echo
    info "客户端配置文件位置:"
    echo "  - 完整配置: /etc/openvpn/client/client.ovpn"
    echo "  - CA证书: /etc/openvpn/client/ca.crt"
    echo
    info "服务管理命令:"
    case "$OS" in
        "alpine")
            echo "  - 启动服务: rc-service openvpn start"
            echo "  - 停止服务: rc-service openvpn stop"
            echo "  - 查看状态: rc-service openvpn status"
            ;;
        *)
            echo "  - 启动服务: systemctl start openvpn@server"
            echo "  - 停止服务: systemctl stop openvpn@server"
            echo "  - 查看状态: systemctl status openvpn@server"
            echo "  - 查看日志: journalctl -u openvpn@server -f"
            ;;
    esac
    echo
    
    # 检查并显示警告
    local warnings=()
    
    # 检查iptables
    if command -v iptables &> /dev/null; then
        if iptables -L INPUT 2>/dev/null | grep -q "DROP\|REJECT" && ! iptables -L INPUT 2>/dev/null | grep -q "1194"; then
            warnings+=("本地防火墙可能阻止了1194端口，请检查iptables规则")
        fi
    fi
    
    # 检查firewalld
    if command -v firewall-cmd &> /dev/null && systemctl is-active firewalld &>/dev/null; then
        if ! firewall-cmd --list-ports 2>/dev/null | grep -q "1194"; then
            warnings+=("firewalld未开放1194端口，请执行: firewall-cmd --permanent --add-port=1194/tcp && firewall-cmd --reload")
        fi
    fi
    
    # 检查SELinux
    if command -v getenforce &> /dev/null && [[ "$(getenforce 2>/dev/null)" == "Enforcing" ]]; then
        warnings+=("SELinux处于强制模式，可能影响OpenVPN运行，如有问题请检查SELinux策略")
    fi
    
    # 检查ufw
    if command -v ufw &> /dev/null && ufw status 2>/dev/null | grep -q "Status: active"; then
        if ! ufw status 2>/dev/null | grep -q "1194"; then
            warnings+=("ufw防火墙未开放1194端口，请执行: ufw allow 1194/tcp")
        fi
    fi
    
    # 显示警告（如果有）
    if [ ${#warnings[@]} -gt 0 ]; then
        warn "注意事项:"
        for warning in "${warnings[@]}"; do
            echo "  - $warning"
        done
        echo
    fi
    
    # 账号和下载提醒
    echo "=================================================="
    success "🔑 VPN账号信息文件位置:"
    echo "   📁 /etc/openvpn/psw-file"
    echo "   👤 用户名: admin"
    echo "   🔒 密码: vpnpass"
    echo
    success "📥 下载客户端配置文件:"
    echo "   📋 scp root@$SERVER_IP:/etc/openvpn/client/client.ovpn ./"
    echo "   📋 或者直接复制 /etc/openvpn/client/client.ovpn 文件内容"
    echo "=================================================="
    echo
}

show_completion_info
