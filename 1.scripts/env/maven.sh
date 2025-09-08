#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-09 00:54:00
# @LastEditTime: 2025-09-09 00:54:00
# @Description: Apache Maven 安装脚本
# @支持系统: RHEL/CentOS/Rocky/AlmaLinux/Amazon Linux 2/Amazon Linux 2023/Debian/Ubuntu
###
# curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/maven.sh | bash

# 基础设置
set -e  # 遇到错误立即退出

# 版本定义
MAVEN_VERSION="3.8.9"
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

# 检查Java环境
check_java() {
    if ! command -v java &> /dev/null; then
        error "Java未安装，Maven需要Java环境"
        info "请先安装Java："
        info "curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/jdk11.sh | bash"
        info "或者："
        info "curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/jdk17.sh | bash"
        exit 1
    fi
    
    local java_version=$(java -version 2>&1 | head -n1)
    success "Java环境检查通过: $java_version"
}

# 安装Maven
install_maven() {
    info "开始检查Maven依赖..."
    
    # 检查Maven是否已安装
    if command -v mvn &> /dev/null; then
        local maven_version=$(mvn -version 2>/dev/null | head -n1)
        success "Maven 已安装: $maven_version"
        return 0
    fi
    
    warn "Maven 未安装，开始安装Maven ${MAVEN_VERSION}..."
    
    local maven_dir="/data/apache-maven-${MAVEN_VERSION}"
    local maven_file="${DOWNLOAD_DIR}/apache-maven-${MAVEN_VERSION}-bin.tar.gz"
    
    # 检查是否已解压安装
    if [[ -d "$maven_dir" && -x "$maven_dir/bin/mvn" ]]; then
        success "Maven 已解压到: $maven_dir"
    else
        # 选择下载源
        local maven_url
        if is_china; then
            info "使用阿里云镜像源"
            maven_url="https://mirrors.aliyun.com/apache/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.tar.gz"
        else
            info "使用Apache官方CDN"
            maven_url="https://dlcdn.apache.org/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.tar.gz"
        fi
        
        # 下载Maven
        download_if_not_exists "$maven_url" "$maven_file"
        
        # 解压安装
        info "解压Maven到 $maven_dir"
        mkdir -p "/data"
        tar -xzf "$maven_file" -C "/data" || {
            error "Maven解压失败"
            return 1
        }
        
        success "Maven解压完成: $maven_dir"
    fi
    
    # 配置环境变量
    if ! grep -q "M2_HOME=$maven_dir" /etc/profile 2>/dev/null; then
        info "配置Maven环境变量到 /etc/profile"
        cat >> /etc/profile << EOF

# Maven 环境变量
export M2_HOME=$maven_dir
export PATH=\$M2_HOME/bin:\$PATH
EOF
        success "Maven环境变量配置完成"
    else
        info "Maven环境变量已存在，跳过配置"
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

# 配置Maven中国镜像源
configure_maven_mirror() {
    info "配置Maven中国镜像源..."
    
    local maven_home=""
    if [[ -n "$M2_HOME" ]]; then
        maven_home="$M2_HOME"
    elif [[ -d "/data/apache-maven-${MAVEN_VERSION}" ]]; then
        maven_home="/data/apache-maven-${MAVEN_VERSION}"
    else
        warn "未找到Maven安装目录，跳过镜像源配置"
        return 0
    fi
    
    local settings_file="$maven_home/conf/settings.xml"
    
    if [[ -f "$settings_file" ]]; then
        # 备份原配置
        cp "$settings_file" "$settings_file.backup"
        
        # 检查是否已配置阿里云镜像
        if grep -q "aliyunmaven" "$settings_file"; then
            info "Maven阿里云镜像已配置"
            return 0
        fi
        
        info "添加阿里云Maven镜像源配置"
        
        # 在mirrors标签中添加阿里云镜像
        sed -i '/<mirrors>/a\
    <mirror>\
      <id>aliyunmaven</id>\
      <mirrorOf>*</mirrorOf>\
      <name>阿里云公共仓库</name>\
      <url>https://maven.aliyun.com/repository/public</url>\
    </mirror>' "$settings_file"
        
        success "Maven阿里云镜像源配置完成"
    else
        warn "未找到Maven配置文件: $settings_file"
    fi
}

# 验证安装
verify_installation() {
    info "验证Maven安装..."
    
    echo "========================================="
    echo "Maven安装验证:"
    echo "========================================="
    
    # 验证Maven
    if command -v mvn &> /dev/null; then
        echo "✓ Maven安装成功"
        echo "  版本信息:"
        mvn -version 2>/dev/null | sed 's/^/    /' || echo "    版本信息获取失败"
    else
        echo "✗ Maven安装失败"
    fi
    
    echo ""
    
    # 验证Java环境
    if command -v java &> /dev/null; then
        echo "✓ Java环境正常"
        echo "  版本信息:"
        java -version 2>&1 | head -n1 | sed 's/^/    /'
    else
        echo "✗ Java环境异常"
    fi
    
    echo ""
    echo "========================================="
    echo "使用说明:"
    echo "========================================="
    echo "1. 重新登录或执行以下命令使环境变量生效:"
    echo "   source /etc/profile"
    echo ""
    echo "2. Maven常用命令:"
    echo "   mvn -version              # 查看Maven版本"
    echo "   mvn clean compile         # 清理并编译项目"
    echo "   mvn clean package         # 清理并打包项目"
    echo "   mvn clean install         # 清理、编译、测试并安装到本地仓库"
    echo ""
    echo "3. Maven配置文件位置:"
    if [[ -n "$M2_HOME" ]]; then
        echo "   全局配置: $M2_HOME/conf/settings.xml"
    fi
    echo "   用户配置: ~/.m2/settings.xml"
    echo "========================================="
}

# 主函数
main() {
    info "开始安装Apache Maven ${MAVEN_VERSION}..."
    
    check_root
    
    # 检查必要命令
    if ! command -v wget &> /dev/null; then
        info "安装wget..."
        if command -v yum &> /dev/null; then
            yum install -y wget
        elif command -v apt-get &> /dev/null; then
            apt-get update && apt-get install -y wget
        fi
    fi
    
    if ! command -v curl &> /dev/null; then
        info "安装curl..."
        if command -v yum &> /dev/null; then
            yum install -y curl
        elif command -v apt-get &> /dev/null; then
            apt-get update && apt-get install -y curl
        fi
    fi
    
    # 创建必要目录
    mkdir -p "$DOWNLOAD_DIR"
    mkdir -p "/data"
    
    # 检查Java环境
    check_java
    
    # 安装Maven
    install_maven
    
    # 配置中国镜像源（如果在中国）
    if is_china; then
        configure_maven_mirror
    fi
    
    # 验证安装
    verify_installation
    
    success "Apache Maven安装完成！"
}

# 执行主函数
main "$@"
