#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2022-07-30 18:03:20
 # @LastEditTime: 2025-09-05 01:30:25
# @Description: 安装Oracle JDK 17脚本
###
# curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/oraclejdk17.sh |bash

# 定义变量
JDK_VERSION="17.0.10_7"
JDK_DIR="/data/jdk-17"
JDK_FILE="OpenJDK17U-jdk_x64_linux_hotspot_${JDK_VERSION//_/+}.tar.gz"

# 检查 wget 是否支持 --show-progress 选项
SHOW_PROGRESS_OPT=""
if wget --help | grep -q '\--show-progress'; then
    SHOW_PROGRESS_OPT="--show-progress"
fi

# 判断是否为中国地区
is_china() {
    if [[ $(curl -sSL https://ipapi.co/country/) = "CN" ]]; then
        return 0
    else
        return 1
    fi
}

# 根据地区选择镜像源
select_mirror() {
    if is_china; then
        echo "检测在中国地区，将使用国内镜像源。"
        # 使用华为云镜像源
        JDK_URL="https://repo.huaweicloud.com/openjdk/${JDK_VERSION//_/+}/${JDK_FILE}"
        # 备用镜像源：阿里云
        JDK_URL_BACKUP="https://mirrors.aliyun.com/openjdk/${JDK_VERSION//_/+}/${JDK_FILE}"
    else
        echo "检测不在中国地区，将使用官方镜像源。"
        # 使用官方 GitHub 源
        JDK_URL="https://github.com/adoptium/temurin17-binaries/releases/download/jdk-${JDK_VERSION//_/+}/${JDK_FILE}"
        # 备用镜像源：Eclipse Adoptium 官方镜像
        JDK_URL_BACKUP="https://api.adoptium.net/v3/binary/latest/17/ga/linux/x64/jdk/hotspot/normal/eclipse"
    fi
}

# 选择镜像源
select_mirror

# 输出彩色信息函数
info() {
    echo -e "\033[32m[INFO] $1\033[0m"
}

error() {
    echo -e "\033[31m[ERROR] $1\033[0m"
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

# 下载JDK安装包函数
download_jdk() {
    local url=$1
    local description=$2
    
    info "正在从${description}下载 JDK 17 安装包..."
    # 使用变量来条件性地添加选项
    wget -q $SHOW_PROGRESS_OPT --timeout=30 --tries=3 -O "$JDK_FILE" "$url"
    return $?
}

# 检查文件是否存在
if [ ! -f "$JDK_FILE" ]; then
    info "开始下载 JDK 17 安装包..."
    
    # 尝试主镜像源
    if is_china; then
        download_jdk "$JDK_URL" "华为云镜像源"
    else
        download_jdk "$JDK_URL" "官方GitHub源"
    fi
    
    # 如果主镜像源下载失败，尝试备用镜像源
    if [ $? -ne 0 ] && [ -n "$JDK_URL_BACKUP" ]; then
        info "主镜像源下载失败，尝试备用镜像源..."
        rm -f "$JDK_FILE" 2>/dev/null  # 清理可能的不完整文件
        
        if is_china; then
            download_jdk "$JDK_URL_BACKUP" "阿里云镜像源"
        else
            download_jdk "$JDK_URL_BACKUP" "Eclipse Adoptium官方镜像"
        fi
        
        # 如果备用源也失败，退出安装
        if [ $? -ne 0 ]; then
            error "所有镜像源下载均失败，请检查网络连接或手动下载安装包"
            exit 1
        fi
    elif [ $? -ne 0 ]; then
        error "下载失败，退出安装"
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
ln -sf "$JDK_DIR/bin/java" /usr/bin/java 2>/dev/null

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

info "JDK 17 安装完成！"