#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-05 14:11:24
# @Description: 简化版JDK17安装脚本 - 专为Amazon Linux优化
###

set -e  # 遇到错误立即退出

# 定义变量
JDK_DIR="/data/jdk-17"
JDK_URL="https://repo.huaweicloud.com/openjdk/17/openjdk-17_linux-x64_bin.tar.gz"
JDK_FILE="openjdk-17_linux-x64_bin.tar.gz"

# 简单的输出函数
echo_info() {
    echo -e "\033[32m[INFO]\033[0m $1"
}

echo_success() {
    echo -e "\033[32m[SUCCESS]\033[0m $1"
}

echo_error() {
    echo -e "\033[31m[ERROR]\033[0m $1"
}

echo_info "开始安装JDK17..."

# 检查是否已安装
if [ -d "$JDK_DIR" ] && [ -x "$JDK_DIR/bin/java" ]; then
    echo_info "JDK 17 已安装在 $JDK_DIR 目录"
    "$JDK_DIR/bin/java" -version
    exit 0
fi

# 创建安装目录
echo_info "创建安装目录: $JDK_DIR"
mkdir -p "$JDK_DIR"
cd "$JDK_DIR" || exit 1

# 下载JDK
if [ ! -f "$JDK_FILE" ]; then
    echo_info "下载JDK17安装包..."
    echo_info "下载地址: $JDK_URL"
    echo_info "文件大小约200MB，请耐心等待..."
    
    # 使用最简单的wget命令
    if wget -O "$JDK_FILE" "$JDK_URL"; then
        echo_success "下载成功"
    else
        echo_error "下载失败"
        rm -f "$JDK_FILE" 2>/dev/null
        exit 1
    fi
else
    echo_info "安装包已存在，跳过下载"
fi

# 解压安装包
echo_info "解压JDK17安装包..."
tar -xzf "$JDK_FILE" -C "$JDK_DIR" --strip-components=1

# 检查解压是否成功
if [ ! -x "$JDK_DIR/bin/java" ]; then
    echo_error "解压失败或JDK文件不完整"
    exit 1
fi

# 创建软链接
echo_info "创建软链接..."
ln -sf "$JDK_DIR/bin/java" /usr/bin/java 2>/dev/null || true

# 配置环境变量
echo_info "配置环境变量..."
if ! grep -q "JAVA_HOME=$JDK_DIR" /etc/profile 2>/dev/null; then
    cat >> /etc/profile << EOF

# JDK 17 环境变量
export JAVA_HOME=$JDK_DIR
export CLASSPATH=\$JAVA_HOME/lib:\$CLASSPATH
export PATH=\$JAVA_HOME/bin:\$PATH
EOF
    echo_info "环境变量已添加到 /etc/profile"
else
    echo_info "环境变量已存在，跳过添加"
fi

# 设置当前会话的环境变量
export JAVA_HOME=$JDK_DIR
export PATH=$JAVA_HOME/bin:$PATH

# 验证安装
echo_info "验证JDK17安装..."
if java -version; then
    echo_success "JDK 17 安装完成！"
    echo_info "Java路径: $JAVA_HOME"
    echo_info "请重新登录或执行 'source /etc/profile' 使环境变量在新会话中生效"
else
    echo_error "JDK安装验证失败"
    exit 1
fi
