#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-05 15:00:17
# @LastEditTime: 2025-09-05 15:00:17
# @Description: Jenkins环境依赖安装脚本 - Java、Maven、Node.js
###
# curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/services/jenkins-env.sh | bash

# 基础设置
set -e  # 遇到错误立即退出

# 路径定义
DOWNLOAD_DIR="/usr/local/src"    # 下载包存放路径
INSTALL_DIR="/opt"               # 服务安装路径  
ENV_DIR="/usr/local"             # 环境依赖路径

# 版本定义
MAVEN_VERSION="3.8.6"
NVM_VERSION="0.40.3"

# 简洁输出函数
info() { echo -e "\e[34m[INFO]\e[0m $1"; }
warn() { echo -e "\e[33m[WARN]\e[0m $1"; }
error() { echo -e "\e[31m[ERROR]\e[0m $1" >&2; }
success() { echo -e "\e[32m[SUCCESS]\e[0m $1"; }

# 判断是否root用户
if [ $(id -u) -ne 0 ]; then
    error "### This script must be run as root !!!"
    exit 1
fi

# 判断是否为中国地区
is_china() {
    if command -v curl &> /dev/null; then
        local country=$(curl -sSL --connect-timeout 3 https://ipinfo.io/country 2>/dev/null | tr -d '\n\r ')
        if [ "$country" = "CN" ]; then
            return 0
        fi
        
        # 检查是否能访问中国特有服务
        if curl -sSL --connect-timeout 3 https://www.baidu.com &> /dev/null; then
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

# 检查命令是否存在
check_command() {
    local cmd="$1"
    if ! command -v "$cmd" &> /dev/null; then
        error "缺少命令: $cmd"
        return 1
    fi
}

# 服务管理
service_action() {
    local action="$1"
    local service="$2"
    
    info "执行: systemctl $action $service"
    if systemctl "$action" "$service"; then
        success "服务操作成功: $action $service"
    else
        error "服务操作失败: $action $service"
        return 1
    fi
}

# 安装Java JDK17
install_java() {
    info "开始检查Java依赖..."
    if command -v java &> /dev/null; then
        local java_version=$(java -version 2>&1 | head -n1)
        success "Java 已安装: $java_version"
        return 0
    fi
    
    warn "Java 未安装，需要安装JDK17..."
    info "JDK17安装过程包括："
    info "1. 检测网络环境和镜像源"
    info "2. 下载JDK17安装包（约200MB，显示进度条）"
    info "3. 解压和配置环境变量"
    info "4. 验证安装结果"
    info ""
    info "开始安装JDK17，请耐心等待..."
    
    # 调用JDK17安装脚本
    if curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/jdk17.sh | bash; then
        success "JDK17 安装完成"
        # 重新加载环境变量
        source /etc/profile 2>/dev/null || true
        export JAVA_HOME=/data/jdk-17
        export PATH=$JAVA_HOME/bin:$PATH
    else
        error "JDK17 安装失败"
        return 1
    fi
}

# 安装Maven
install_maven() {
    info "开始检查Maven依赖..."
    if command -v mvn &> /dev/null; then
        local maven_version=$(mvn -version 2>/dev/null | head -n1)
        success "Maven 已安装: $maven_version"
        return 0
    fi
    
    warn "Maven 未安装，开始安装Maven ${MAVEN_VERSION}..."
    
    local maven_dir="/data/apache-maven-${MAVEN_VERSION}"
    local maven_file="${DOWNLOAD_DIR}/apache-maven-${MAVEN_VERSION}-bin.tar.gz"
    
    # 选择下载源
    local maven_url
    if is_china; then
        info "检测在中国地区，使用阿里云镜像源"
        maven_url="https://mirrors.aliyun.com/apache/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.tar.gz"
    else
        info "检测不在中国地区，使用Apache官方源"
        maven_url="https://archive.apache.org/dist/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.tar.gz"
    fi
    
    # 下载Maven
    download_if_not_exists "$maven_url" "$maven_file"
    
    # 解压安装
    info "解压Maven到 $maven_dir"
    mkdir -p "$maven_dir"
    tar -xzf "$maven_file" -C "/data" || {
        error "Maven解压失败"
        return 1
    }
    
    # 配置环境变量
    if ! grep -q "M2_HOME=$maven_dir" /etc/profile 2>/dev/null; then
        info "配置Maven环境变量..."
        cat >> /etc/profile << EOF

# Maven 环境变量
export M2_HOME=$maven_dir
export PATH=\$M2_HOME/bin:\$PATH
EOF
        success "Maven环境变量配置完成"
    fi
    
    # 设置当前会话环境变量
    export M2_HOME="$maven_dir"
    export PATH="$M2_HOME/bin:$PATH"
    
    # 创建软链接
    ln -sf "$maven_dir/bin/mvn" /usr/local/bin/mvn 2>/dev/null || true
    
    # 验证安装
    if command -v mvn &> /dev/null; then
        success "Maven 安装完成: $(mvn -version | head -n1)"
    else
        error "Maven 安装验证失败"
        return 1
    fi
}

# 安装Node.js (通过NVM)
install_nodejs() {
    info "开始检查Node.js依赖..."
    if command -v node &> /dev/null; then
        local node_version=$(node -v 2>/dev/null)
        success "Node.js 已安装: $node_version"
        return 0
    fi
    
    warn "Node.js 未安装，开始安装NVM ${NVM_VERSION}..."
    
    local nvm_dir="/root/.nvm"
    local nvm_file="${DOWNLOAD_DIR}/nvm-${NVM_VERSION}.tar.gz"
    
    # 选择下载源
    local nvm_url
    if is_china; then
        info "检测在中国地区，使用GitHub镜像源"
        nvm_url="https://ghproxy.com/https://github.com/nvm-sh/nvm/archive/refs/tags/v${NVM_VERSION}.tar.gz"
    else
        info "检测不在中国地区，使用GitHub官方源"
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
    
    # 配置NVM环境变量
    if ! grep -q "NVM_DIR=" ~/.bashrc 2>/dev/null; then
        info "配置NVM环境变量..."
        cat >> ~/.bashrc << EOF

# NVM 环境变量
export NVM_DIR="$nvm_dir"
[ -s "\$NVM_DIR/nvm.sh" ] && \. "\$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "\$NVM_DIR/bash_completion" ] && \. "\$NVM_DIR/bash_completion"  # This loads nvm bash_completion
EOF
        success "NVM环境变量配置完成"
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

# 主函数
main() {
    info "开始安装Jenkins环境依赖..."
    info "将安装: Java JDK17、Maven ${MAVEN_VERSION}、Node.js (via NVM ${NVM_VERSION})"
    info ""
    
    # 检查必要命令
    check_command "curl"
    check_command "wget"
    check_command "tar"
    
    # 创建必要目录
    mkdir -p "$DOWNLOAD_DIR"
    mkdir -p "$INSTALL_DIR"
    mkdir -p "$ENV_DIR"
    
    # 安装各个组件
    install_java
    install_maven
    install_nodejs
    
    info ""
    success "Jenkins环境依赖安装完成！"
    info "已安装组件："
    info "- Java: $(java -version 2>&1 | head -n1 || echo '未检测到')"
    info "- Maven: $(mvn -version 2>/dev/null | head -n1 || echo '未检测到')"
    info "- Node.js: $(node -v 2>/dev/null || echo '未检测到')"
    info "- NPM: $(npm -v 2>/dev/null || echo '未检测到')"
    info ""
    info "请重新登录或执行以下命令使环境变量生效："
    info "source /etc/profile && source ~/.bashrc"
}

# 执行主函数
main "$@"