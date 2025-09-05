#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2022-07-30 18:03:20
# @LastEditTime: 2025-09-05 10:10:02
# @Description: 安装Oracle JDK 17脚本
###
# curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/jdk17.sh |bash

# 定义变量
JDK_DIR="/data/jdk-17"

# 检查 wget 是否支持 --show-progress 选项
SHOW_PROGRESS_OPT=""
if wget --help | grep -q '\--show-progress'; then
    SHOW_PROGRESS_OPT="--show-progress"
fi

# 判断是否为中国地区
is_china() {
    # 优先使用IP地理位置检测
    if command -v curl &> /dev/null; then
        # 尝试多个IP检测服务
        local country=""
        
        # 方法1: ipapi.co
        country=$(curl -sSL --connect-timeout 3 https://ipapi.co/country/ 2>/dev/null | tr -d '\n\r ')
        if [ "$country" = "CN" ]; then
            return 0
        fi
        
        # 方法2: ipinfo.io
        country=$(curl -sSL --connect-timeout 3 https://ipinfo.io/country 2>/dev/null | tr -d '\n\r ')
        if [ "$country" = "CN" ]; then
            return 0
        fi
        
        # 方法3: 检查是否能访问中国特有服务
        if curl -sSL --connect-timeout 3 https://www.baidu.com &> /dev/null; then
            # 进一步验证：检查是否真的在中国（而不是海外能访问百度）
            local ip_region=$(curl -sSL --connect-timeout 3 "https://ipapi.co/json/" 2>/dev/null | grep -o '"country_code":"[^"]*"' | cut -d'"' -f4)
            if [ "$ip_region" = "CN" ]; then
                return 0
            fi
        fi
    fi
    
    # 如果所有检测都失败，默认使用官方源（更安全）
    return 1
}

# 根据地区选择镜像源
select_mirror() {
    # 获取当前IP信息用于调试
    local current_ip=""
    local current_country=""
    
    if command -v curl &> /dev/null; then
        current_ip=$(curl -sSL --connect-timeout 3 https://ipinfo.io/ip 2>/dev/null)
        current_country=$(curl -sSL --connect-timeout 3 https://ipinfo.io/country 2>/dev/null | tr -d '\n\r ')
        info "当前IP: $current_ip, 检测到的国家: $current_country"
    fi
    
    if is_china; then
        info "检测在中国地区，将使用华为云镜像源"
        # 使用华为云镜像源
        JDK_URL="https://repo.huaweicloud.com/openjdk/17/openjdk-17_linux-x64_bin.tar.gz"
        JDK_FILE="openjdk-17_linux-x64_bin.tar.gz"
    else
        info "检测不在中国地区，将使用官方GitHub镜像源"
        # 使用官方 GitHub 源
        JDK_URL="https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.10+7/OpenJDK17U-jdk_x64_linux_hotspot_17.0.10_7.tar.gz"
        JDK_FILE="OpenJDK17U-jdk_x64_linux_hotspot_17.0.10_7.tar.gz"
    fi
    
    info "选择的下载源: $JDK_URL"
}

# 选择镜像源
select_mirror

# 输出彩色信息函数
info() {
    echo -e "\033[32m[INFO]\033[0m $1"
}

warn() {
    echo -e "\033[33m[WARN]\033[0m $1"
}

error() {
    echo -e "\033[31m[ERROR]\033[0m $1"
}

# 检查是否已安装
if [ -d "$JDK_DIR" ] && [ -x "$JDK_DIR/bin/java" ]; then
    info "JDK 17 已安装在 $JDK_DIR 目录"
    "$JDK_DIR/bin/java" -version
    exit 0
fi

# 创建安装目录
info "创建安装目录 $JDK_DIR"
mkdir -p "$JDK_DIR"
cd "$JDK_DIR" || exit 1

# 下载JDK安装包函数
download_jdk() {
    local url=$1
    local description=$2
    
    info "正在从${description}下载 JDK 17 安装包..."
    info "下载地址: $url"
    info "目标文件: $JDK_FILE"
    info "文件大小约200MB，请耐心等待..."
    
    # 使用wget显示进度条
    if wget --progress=bar:force $SHOW_PROGRESS_OPT --timeout=60 --tries=3 -O "$JDK_FILE" "$url"; then
        info "从${description}下载成功"
        return 0
    else
        warn "从${description}下载失败"
        rm -f "$JDK_FILE" 2>/dev/null  # 清理可能的不完整文件
        return 1
    fi
}

# 检查文件是否存在
if [ ! -f "$JDK_FILE" ]; then
    info "开始下载 JDK 17 安装包..."
    
    # 下载JDK
    if is_china; then
        download_jdk "$JDK_URL" "华为云镜像源"
    else
        download_jdk "$JDK_URL" "官方GitHub源"
    fi
    
    # 如果下载失败，退出安装
    if [ $? -ne 0 ]; then
        error "下载失败，请检查网络连接或手动下载安装包"
        error "您可以尝试手动下载: $JDK_URL"
        error "下载后请将文件放置在 $JDK_DIR/$JDK_FILE 并重新运行脚本"
        exit 1
    fi
    
    info "JDK 17 安装包下载完成"
fi

# 解压安装包
info "解压 JDK 17 安装包到 $JDK_DIR"
tar -xzf "$JDK_FILE" -C "$JDK_DIR" --strip-components=1

# 检查解压是否成功
if [ ! -x "$JDK_DIR/bin/java" ]; then
    error "解压失败或JDK文件不完整"
    exit 1
fi

# 创建软链接
info "创建软链接"
ln -sf "$JDK_DIR/bin/java" /usr/bin/java 2>/dev/null || warn "创建软链接到/usr/bin/java失败，可能需要sudo权限"

# 配置环境变量
if grep -q "JAVA_HOME=$JDK_DIR" /etc/profile; then
    info "JAVA_HOME 环境变量已存在，无需添加"
else
    info "添加环境变量到 /etc/profile"
    cat >> /etc/profile << EOF

# JDK 17 环境变量
export JAVA_HOME=$JDK_DIR
export CLASSPATH=\$JAVA_HOME/lib:\$CLASSPATH
export PATH=\$JAVA_HOME/bin:\$PATH
EOF
fi

# 使环境变量生效并验证安装
info "验证 JDK 17 安装"
source /etc/profile
java -version

if [ $? -eq 0 ]; then
    info "JDK 17 安装完成！"
else
    error "JDK 安装验证失败，请检查安装过程"
    exit 1
fi