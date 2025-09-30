#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-09 01:28:00
# @LastEditTime: 2025-09-30 14:45:00
# @Description: OpenVPN服务安装脚本
# @支持系统: RHEL/CentOS/Rocky/AlmaLinux/Fedora/Amazon Linux/Oracle Linux/Debian/Ubuntu/Mint/Kali/SUSE/openSUSE/Arch/Manjaro/Alpine/Aliyun Linux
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
        OS_LIKE=$ID_LIKE
        
        # 处理阿里云Linux特殊情况
        if [[ "$OS" == "alinux" || "$OS" == "aliyun" ]]; then
            # 将alinux映射为更通用的系统类型
            OS_ORIGINAL=$OS
            OS="aliyun"
            info "检测到阿里云Linux系统: $OS_ORIGINAL $OS_VERSION，将使用兼容模式"
        # 检查ID_LIKE字段，处理类似RHEL的系统
        elif [[ -n "$OS_LIKE" && "$OS_LIKE" =~ (rhel|fedora|centos) ]]; then
            info "检测到类 RHEL 系统: $OS (兼容性: $OS_LIKE)"
            # 保存原始系统类型
            OS_ORIGINAL=$OS
            # 如果是类似 RHEL 的系统，则使用 rhel 兼容模式
            OS="rhel"
        fi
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
        "rhel"|"centos"|"rocky"|"almalinux"|"fedora"|"amzn"|"ol"|"aliyun")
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
            info "支持的系统: RHEL/CentOS/Rocky/AlmaLinux/Fedora/Amazon Linux/Oracle Linux/Debian/Ubuntu/Mint/Kali/SUSE/openSUSE/Arch/Manjaro/Alpine/Aliyun Linux"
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
keepalive 10 120  # 保持连接的时间
max-clients 100  # 设置最大客户端数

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
push "dhcp-option DNS 223.5.5.5"   # 下发阿里DNS
push "dhcp-option DNS 8.8.8.8"     # 下发Google DNS作为备用

# 下发路由配置
push "redirect-gateway def1"  # 下发默认路由，所有流量走VPN
# 静态路由下发参考（如果需要下发特定内网网段路由）
# push "route 192.168.0.0 255.255.0.0"  # 下发到 192.168.0.0/16 网段的路由
# push "route 10.0.0.0 255.0.0.0"      # 下发到 10.0.0.0/8 网段的路由
# push "route 172.16.0.0 255.240.0.0"  # 下发到 172.16.0.0/12 网段的路由

# 日志设置
verb 3
log /etc/openvpn/openvpn.log
log-append /etc/openvpn/openvpn.log
status /etc/openvpn/openvpn-status.log

EOF

touch openvpn-password.log

# 检查并创建 openvpn 用户和组
check_openvpn_user() {
    info "检查 OpenVPN 用户和组..."
    
    # 检查 openvpn 组是否存在
    if ! getent group openvpn >/dev/null 2>&1; then
        info "创建 openvpn 组"
        groupadd -r openvpn
    fi
    
    # 检查 openvpn 用户是否存在
    if ! getent passwd openvpn >/dev/null 2>&1; then
        info "创建 openvpn 用户"
        useradd -r -g openvpn -s /bin/false -d /var/lib/openvpn openvpn
    fi
    
    success "OpenVPN 用户和组检查完成"
}

check_openvpn_user

# 创建 openvpn-server 服务所需的目录
mkdir -p /run/openvpn-server
chown openvpn:openvpn /run/openvpn-server

# 设置文件所有者和权限
chown openvpn:openvpn * -R
chmod 600 *.key *.crt 2>/dev/null || true
chmod 644 *.conf 2>/dev/null || true
chmod 755 *.sh 2>/dev/null || true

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
    
    # 添加通用MASQUERADE规则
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
        "aliyun")
            # 阿里云Linux保存规则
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
# 创建基本的服务单元文件（如果需要）
create_basic_service_unit() {
    if [ ! -d "/etc/systemd/system" ]; then
        return 1
    fi
    
    info "创建基本的 OpenVPN 服务单元文件"
    cat > /etc/systemd/system/openvpn.service <<EOF
[Unit]
Description=OpenVPN service
After=network.target

[Service]
Type=simple
ExecStart=/usr/sbin/openvpn --config /etc/openvpn/server.conf
WorkingDirectory=/etc/openvpn
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
    
    systemctl daemon-reload
    systemctl enable openvpn
    systemctl restart openvpn
    return 0
}

# 根据系统类型启动服务
start_openvpn_service() {
    info "启动OpenVPN服务..."
    
    # 检查可用的服务单元文件
    check_service_unit() {
        local service_name="$1"
        if command -v systemctl &> /dev/null; then
            if systemctl list-unit-files | grep -q "$service_name"; then
                return 0  # 服务单元存在
            fi
        fi
        return 1  # 服务单元不存在
    }
    
    case "$OS" in
        "alpine")
            # Alpine Linux使用OpenRC
            rc-update add openvpn default 2>/dev/null || true
            rc-service openvpn start 2>/dev/null || service openvpn start
            ;;
        "aliyun")
            # 阿里云Linux使用systemd，但需要检查服务单元文件
            if command -v systemctl &> /dev/null; then
                # 检查不同的服务单元名称，优先使用 openvpn-server@server.service
                if check_service_unit "openvpn-server@server.service"; then
                    info "使用 openvpn-server@server 服务单元"
                    systemctl enable openvpn-server@server
                    systemctl restart openvpn-server@server
                elif check_service_unit "openvpn@server.service"; then
                    info "使用 openvpn@server 服务单元"
                    systemctl enable openvpn@server
                    systemctl restart openvpn@server
                elif check_service_unit "openvpn.service"; then
                    info "使用 openvpn 服务单元"
                    systemctl enable openvpn
                    systemctl restart openvpn
                else
                    # 检查是否有模板服务文件
                    if [ -f "/usr/lib/systemd/system/openvpn-server@.service" ]; then
                        info "发现 openvpn-server@ 模板服务文件，尝试使用"
                        # 确保配置文件路径正确
                        if [ ! -f "/etc/openvpn/server/server.conf" ]; then
                            mkdir -p /etc/openvpn/server
                            cp /etc/openvpn/server.conf /etc/openvpn/server/server.conf
                            chown openvpn:openvpn /etc/openvpn/server/server.conf
                        fi
                        systemctl enable openvpn-server@server
                        systemctl restart openvpn-server@server
                    else
                        warn "未找到 OpenVPN 服务单元文件，尝试创建并使用基本服务单元"
                        # 尝试创建一个基本的服务配置
                        if create_basic_service_unit; then
                            info "已创建并启用基本服务单元"
                        else
                            warn "创建服务单元失败，尝试使用传统方式启动"
                            # 备用方案：使用service命令
                            service openvpn start || {
                                warn "使用 service 命令启动失败，尝试直接运行 openvpn"
                                nohup openvpn --config /etc/openvpn/server.conf --daemon &>/dev/null &
                            }
                        fi
                    fi
                fi
            else
                # 备用方案：使用service命令
                service openvpn start || {
                    warn "使用 service 命令启动失败，尝试直接运行 openvpn"
                    nohup openvpn --config /etc/openvpn/server.conf --daemon &>/dev/null &
                }
            fi
            ;;
        *)
            # 其他系统使用systemd
            if command -v systemctl &> /dev/null; then
                # 检查不同的服务单元名称
                if check_service_unit "openvpn-server@server.service"; then
                    systemctl enable openvpn-server@server
                    systemctl restart openvpn-server@server
                elif check_service_unit "openvpn@server.service"; then
                    systemctl enable openvpn@server
                    systemctl restart openvpn@server
                elif check_service_unit "openvpn.service"; then
                    systemctl enable openvpn
                    systemctl restart openvpn
                else
                    # 检查是否有模板服务文件
                    if [ -f "/usr/lib/systemd/system/openvpn-server@.service" ]; then
                        info "发现 openvpn-server@ 模板服务文件，尝试使用"
                        # 确保配置文件路径正确
                        if [ ! -f "/etc/openvpn/server/server.conf" ]; then
                            mkdir -p /etc/openvpn/server
                            cp /etc/openvpn/server.conf /etc/openvpn/server/server.conf
                            chown openvpn:openvpn /etc/openvpn/server/server.conf
                        fi
                        systemctl enable openvpn-server@server
                        systemctl restart openvpn-server@server
                    elif [ -f "/usr/lib/systemd/system/openvpn@.service" ]; then
                        info "发现 openvpn@ 模板服务文件，尝试使用"
                        systemctl enable openvpn@server
                        systemctl restart openvpn@server
                    else
                        warn "未找到 OpenVPN 服务单元文件，尝试创建并使用基本服务单元"
                        if create_basic_service_unit; then
                            info "已创建并启用基本服务单元"
                        else
                            warn "创建服务单元失败，尝试使用传统方式启动"
                            service openvpn start || {
                                warn "使用 service 命令启动失败，尝试直接运行 openvpn"
                                nohup openvpn --config /etc/openvpn/server.conf --daemon &>/dev/null &
                            }
                        fi
                    fi
                fi
            else
                # 备用方案：使用service命令
                service openvpn start || {
                    warn "使用 service 命令启动失败，尝试直接运行 openvpn"
                    nohup openvpn --config /etc/openvpn/server.conf --daemon &>/dev/null &
                }
            fi
            ;;
    esac
    
    # 验证服务是否成功启动
    sleep 3
    if pgrep -x "openvpn" > /dev/null; then
        success "OpenVPN服务已成功启动"
    else
        error "OpenVPN服务启动失败，正在进行诊断..."
        
        # 诊断服务状态
        if command -v systemctl &> /dev/null; then
            warn "查看服务状态:"
            systemctl status openvpn-server@server 2>/dev/null || systemctl status openvpn@server 2>/dev/null || systemctl status openvpn 2>/dev/null || true
            
            warn "查看服务日志:"
            journalctl -u openvpn-server@server --no-pager -n 10 2>/dev/null || journalctl -u openvpn@server --no-pager -n 10 2>/dev/null || journalctl -u openvpn --no-pager -n 10 2>/dev/null || true
        fi
        
        # 检查常见问题
        warn "检查常见问题:"
        
        # 检查证书文件
        if [ ! -f "/etc/openvpn/ca.crt" ]; then
            error "CA证书文件不存在: /etc/openvpn/ca.crt"
        fi
        if [ ! -f "/etc/openvpn/server.crt" ]; then
            error "服务器证书文件不存在: /etc/openvpn/server.crt"
        fi
        if [ ! -f "/etc/openvpn/server.key" ]; then
            error "服务器私钥文件不存在: /etc/openvpn/server.key"
        fi
        if [ ! -f "/etc/openvpn/dh.pem" ]; then
            error "DH参数文件不存在: /etc/openvpn/dh.pem"
        fi
        if [ ! -f "/etc/openvpn/checkpwd.sh" ]; then
            error "密码验证脚本不存在: /etc/openvpn/checkpwd.sh"
        fi
        
        # 检查用户和组
        if ! getent passwd openvpn >/dev/null 2>&1; then
            error "openvpn 用户不存在"
        fi
        if ! getent group openvpn >/dev/null 2>&1; then
            error "openvpn 组不存在"
        fi
        
        # 检查端口占用
        if netstat -tlnp 2>/dev/null | grep -q ":1194 "; then
            warn "1194端口已被占用:"
            netstat -tlnp 2>/dev/null | grep ":1194 " || true
        fi
        
        # 尝试手动启动
        warn "systemd 服务启动失败，尝试手动启动 OpenVPN..."
        warn "手动启动命令: nohup openvpn --config /etc/openvpn/server.conf --daemon &"
        nohup openvpn --config /etc/openvpn/server.conf --daemon &>/dev/null &
        sleep 2
        
        if pgrep -x "openvpn" > /dev/null; then
            success "OpenVPN 已通过手动方式启动"
            info "如需停止服务，请使用: pkill openvpn"
            info "如需重启服务，请使用: pkill openvpn && nohup openvpn --config /etc/openvpn/server.conf --daemon &"
        else
            error "OpenVPN 手动启动也失败，请检查配置文件: /etc/openvpn/server.conf"
            error "可以尝试手动运行: openvpn --config /etc/openvpn/server.conf"
            return 1
        fi
    fi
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

# 注意：已移除自动检测内网网段功能，如需要下发特定内网路由，请参考上面的静态路由配置

##### vpn客户端配置文件（内嵌证书） #####
info "生成客户端配置文件..."
cat >/etc/openvpn/client/client.ovpn <<EOF
client
dev tun   # 支持创建tun路由ip通道或tap以太网通道
port 1194 # 服务器监听端口
proto tcp # 支持TCP/udp
remote $SERVER_IP # vpn服务器地址

# 客户端路由配置（服务端已下发默认路由）

# 断线自动重新连
resolv-retry infinite

auth-nocache    # 密码不存内存
auth-user-pass  # 输入密码认证
#auth-user-pass pass.txt # 保存自动登录密码

remote-cert-tls server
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
