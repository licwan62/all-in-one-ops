#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-09 00:53:00
# @LastEditTime: 2025-09-09 00:53:00
# @Description: NVM (Node Version Manager) 安装脚本
# @支持系统: RHEL/CentOS/Rocky/AlmaLinux/Amazon Linux 2/Amazon Linux 2023/Debian/Ubuntu
###
# curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/nvm.sh | bash

# 基础设置
set -e  # 遇到错误立即退出

# 版本定义
NVM_VERSION="0.40.3"
DOWNLOAD_DIR="/usr/local/src"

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

# 判断是否为中国地区
is_china() {
    if command -v curl &> /dev/null; then
        local country=$(curl -sSL --connect-timeout 3 https://ipinfo.io/country 2>/dev/null | tr -d '\n\r ')
        if [ "$country" = "CN" ]; then
            return 0
        fi
    fi
    return 1
}

# 检查文件是否存在，存在则跳过下载
download_if_not_exists() {
    local url="$1"
    local file="$2"
    
    [[ ! -d "$(dirname "$file")" ]] && mkdir -p "$(dirname "$file")"
    
    if [[ -f "$file" ]]; then
        warn "文件已存在，跳过下载: $file"
        return 0
    fi
    
    info "下载: $url"
    if wget --timeout=60 --tries=3 -O "$file" "$url"; then
        success "下载完成: $file"
    else
        error "下载失败: $url"
        return 1
    fi
}

# 安装NVM和Node.js
install_nvm() {
    info "开始检查Node.js依赖..."
    
    # 检查是否已安装Node.js
    if command -v node &> /dev/null; then
        local node_version=$(node -v 2>/dev/null)
        success "Node.js 已安装: $node_version"
        return 0
    fi
    
    # 检查是否已安装NVM
    local nvm_dir="/root/.nvm"
    if [[ -s "$nvm_dir/nvm.sh" ]]; then
        success "NVM 已安装在: $nvm_dir"
        # 加载NVM并检查Node.js
        export NVM_DIR="$nvm_dir"
        [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
        
        if command -v node &> /dev/null; then
            local node_version=$(node -v 2>/dev/null)
            success "Node.js 已通过NVM安装: $node_version"
            return 0
        fi
    fi
    
    warn "NVM 未安装，开始安装NVM ${NVM_VERSION}..."
    
    local nvm_file="${DOWNLOAD_DIR}/nvm-${NVM_VERSION}.tar.gz"
    
    # 选择下载源
    local nvm_url
    if is_china; then
        info "使用GitHub镜像源"
        nvm_url="https://ghproxy.com/https://github.com/nvm-sh/nvm/archive/refs/tags/v${NVM_VERSION}.tar.gz"
    else
        info "使用GitHub官方源"
        nvm_url="https://github.com/nvm-sh/nvm/archive/refs/tags/v${NVM_VERSION}.tar.gz"
    fi
    
    # 下载NVM
    download_if_not_exists "$nvm_url" "$nvm_file"
    
    # 解压安装
    info "解压NVM到 $nvm_dir"
    mkdir -p "$nvm_dir"
    tar -xzf "$nvm_file" -C "$nvm_dir" --strip-components=1 || {
        error "NVM解压失败"
        return 1
    }
    
    # 配置NVM环境变量到root用户
    if ! grep -q "NVM_DIR=" ~/.bashrc 2>/dev/null; then
        info "配置NVM环境变量到 ~/.bashrc"
        cat >> ~/.bashrc << EOF

# NVM 环境变量
export NVM_DIR="$nvm_dir"
[ -s "\$NVM_DIR/nvm.sh" ] && \. "\$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "\$NVM_DIR/bash_completion" ] && \. "\$NVM_DIR/bash_completion"  # This loads nvm bash_completion
EOF
        success "NVM环境变量配置完成"
    fi
    
    # 配置NVM环境变量到全局profile
    if ! grep -q "NVM_DIR=" /etc/profile 2>/dev/null; then
        info "配置NVM环境变量到 /etc/profile"
        cat >> /etc/profile << EOF

# NVM 环境变量 (全局)
export NVM_DIR="$nvm_dir"
[ -s "\$NVM_DIR/nvm.sh" ] && \. "\$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "\$NVM_DIR/bash_completion" ] && \. "\$NVM_DIR/bash_completion"  # This loads nvm bash_completion
EOF
        success "NVM全局环境变量配置完成"
    fi
    
    # 加载NVM
    export NVM_DIR="$nvm_dir"
    [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
    
    # 安装最新LTS版本的Node.js
    if command -v nvm &> /dev/null; then
        info "安装Node.js LTS版本..."
        nvm install --lts
        nvm use --lts
        nvm alias default lts/*
        
        # 创建全局软链接
        local node_path=$(nvm which current)
        local npm_path=$(dirname "$node_path")/npm
        
        ln -sf "$node_path" /usr/local/bin/node 2>/dev/null || true
        ln -sf "$npm_path" /usr/local/bin/npm 2>/dev/null || true
        
        # 验证安装
        if command -v node &> /dev/null; then
            success "Node.js 安装完成: $(node -v)"
            success "NPM 版本: $(npm -v)"
        else
            error "Node.js 安装验证失败"
            return 1
        fi
    else
        error "NVM 安装失败"
        return 1
    fi
}

# 验证安装
verify_installation() {
    info "验证NVM和Node.js安装..."
    
    echo "========================================="
    echo "NVM和Node.js安装验证:"
    echo "========================================="
    
    # 验证NVM
    if [[ -s "/root/.nvm/nvm.sh" ]]; then
        echo "✓ NVM安装成功: /root/.nvm"
        
        # 加载NVM并检查版本
        export NVM_DIR="/root/.nvm"
        [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
        
        if command -v nvm &> /dev/null; then
            echo "  NVM版本: $(nvm --version)"
        fi
    else
        echo "✗ NVM安装失败"
    fi
    
    echo ""
    
    # 验证Node.js
    if command -v node &> /dev/null; then
        echo "✓ Node.js安装成功"
        echo "  Node.js版本: $(node -v)"
        echo "  NPM版本: $(npm -v)"
    else
        echo "✗ Node.js安装失败"
    fi
    
    echo ""
    echo "========================================="
    echo "使用说明:"
    echo "========================================="
    echo "1. 重新登录或执行以下命令使环境变量生效:"
    echo "   source ~/.bashrc"
    echo ""
    echo "2. NVM常用命令:"
    echo "   nvm list                 # 显示已安装的Node.js版本"
    echo "   nvm install 18           # 安装Node.js 18"
    echo "   nvm use 18               # 切换到Node.js 18"
    echo "   nvm alias default 18     # 设置默认版本"
    echo ""
    echo "3. Node.js和NPM已创建全局软链接，可直接使用"
    echo "========================================="
}

# 主函数
main() {
    info "开始安装NVM和Node.js..."
    
    check_root
    
    # 检查必要命令
    if ! command -v curl &> /dev/null; then
        info "安装curl..."
        if command -v yum &> /dev/null; then
            yum install -y curl
        elif command -v apt-get &> /dev/null; then
            apt-get update && apt-get install -y curl
        fi
    fi
    
    if ! command -v wget &> /dev/null; then
        info "安装wget..."
        if command -v yum &> /dev/null; then
            yum install -y wget
        elif command -v apt-get &> /dev/null; then
            apt-get update && apt-get install -y wget
        fi
    fi
    
    # 创建必要目录
    mkdir -p "$DOWNLOAD_DIR"
    
    # 安装NVM和Node.js
    install_nvm
    
    # 验证安装
    verify_installation
    
    success "NVM和Node.js安装完成！"
}

# 执行主函数
main "$@"
