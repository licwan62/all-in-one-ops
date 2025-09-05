#!/bin/bash
###
# @Author: Logan.Li
# @Date: 2025-09-05 10:21:09
# @LastEditTime: 2025-09-05 10:21:09
# @Description: Shell脚本简洁模板 - 短小精悍，实用为主
###

# 基础设置
set -e  # 遇到错误立即退出

# 路径定义
DOWNLOAD_DIR="/usr/local/src"    # 下载包存放路径
INSTALL_DIR="/opt"               # 服务安装路径  
ENV_DIR="/usr/local"             # 环境依赖路径

# 简洁输出函数
info() { echo -e "\e[34m[INFO]\e[0m $1"; }
warn() { echo -e "\e[33m[WARN]\e[0m $1"; }
error() { echo -e "\e[31m[ERROR]\e[0m $1" >&2; }
success() { echo -e "\e[32m[SUCCESS]\e[0m $1"; }

# 检查是否为root权限（需要时取消注释）
# check_root() {
#     [[ $EUID -ne 0 ]] && { error "需要root权限运行"; exit 1; }
# }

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
    if curl -fsSL -o "$file" "$url"; then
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

# 检查并安装依赖
install_dependency() {
    local name="$1"
    local check_cmd="$2"
    local install_url="$3"
    
    info "检查 $name..."
    if command -v "$check_cmd" &> /dev/null; then
        success "$name 已安装"
        return 0
    fi
    
    warn "$name 未安装，开始安装..."
    curl -s "$install_url" | bash
}

# 服务管理（简化版）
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

# 主函数
main() {
    info "脚本开始执行..."
    
    # 基础检查（根据需要启用）
    # check_root
    # check_command "curl"
    # check_command "systemctl"
    
    # ========================================
    # 在这里添加具体安装逻辑
    # ========================================
    
    # 示例1: 安装JDK环境
    # install_dependency "JDK17" "java" "https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/jdk17.sh"
    
    # 示例2: 下载安装包
    # download_if_not_exists "https://example.com/redis.tar.gz" "$DOWNLOAD_DIR/redis.tar.gz"
    
    # 示例3: 解压到指定目录
    # tar -xzf "$DOWNLOAD_DIR/redis.tar.gz" -C "$INSTALL_DIR/"
    
    # 示例4: 服务管理
    # service_action "start" "redis"
    # service_action "enable" "redis"
    
    success "所有操作完成！"
}

# ============================================================================
# 使用说明
# ============================================================================
# 
# 路径规范:
# - 下载包: /usr/local/src/
# - 服务安装: /opt/
# - 环境依赖: /usr/local/
#
# 使用方法:
# 1. 复制模板，修改@Description
# 2. 在main()函数中添加具体逻辑
# 3. 根据需要启用检查函数
# 4. 执行脚本测试
#
# ============================================================================

# 执行主函数
main "$@"
