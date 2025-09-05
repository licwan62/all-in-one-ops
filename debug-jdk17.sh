#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-05 13:53:20
# @Description: JDK17 调试安装脚本
###

# 启用调试模式
set -x
set -e

echo "=== JDK17 调试安装脚本开始 ==="

# 定义变量
JDK_DIR="/data/jdk-17"
echo "JDK_DIR: $JDK_DIR"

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

success() {
    echo -e "\033[32m[SUCCESS]\033[0m $1"
}

info "开始检查系统环境..."

# 检查系统信息
info "当前系统信息:"
cat /etc/os-release

# 检查网络连接
info "检查网络连接..."
if ping -c 1 8.8.8.8 &> /dev/null; then
    success "网络连接正常"
else
    warn "网络连接可能有问题"
fi

# 检查是否已安装
info "检查是否已安装JDK..."
if [ -d "$JDK_DIR" ] && [ -x "$JDK_DIR/bin/java" ]; then
    info "JDK 17 已安装在 $JDK_DIR 目录"
    "$JDK_DIR/bin/java" -version
    exit 0
fi

# 检查磁盘空间
info "检查磁盘空间..."
df -h /data 2>/dev/null || df -h /

# 创建安装目录
info "创建安装目录 $JDK_DIR"
mkdir -p "$JDK_DIR"
cd "$JDK_DIR" || exit 1

# 简化的下载逻辑，直接使用华为云镜像
JDK_URL="https://repo.huaweicloud.com/openjdk/17/openjdk-17_linux-x64_bin.tar.gz"
JDK_FILE="openjdk-17_linux-x64_bin.tar.gz"

info "下载地址: $JDK_URL"
info "目标文件: $JDK_FILE"

# 检查文件是否存在
if [ ! -f "$JDK_FILE" ]; then
    info "开始下载 JDK 17 安装包..."
    
    # 使用curl下载，显示进度
    if curl -L -o "$JDK_FILE" "$JDK_URL"; then
        success "下载成功"
    else
        error "下载失败"
        exit 1
    fi
else
    info "安装包已存在，跳过下载"
fi

# 检查下载的文件
info "检查下载的文件..."
ls -la "$JDK_FILE"
file "$JDK_FILE"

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
ln -sf "$JDK_DIR/bin/java" /usr/bin/java 2>/dev/null || warn "创建软链接到/usr/bin/java失败"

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
export JAVA_HOME=$JDK_DIR
export PATH=$JAVA_HOME/bin:$PATH

java -version

if [ $? -eq 0 ]; then
    success "JDK 17 安装完成！"
else
    error "JDK 安装验证失败，请检查安装过程"
    exit 1
fi

echo "=== JDK17 调试安装脚本结束 ==="
