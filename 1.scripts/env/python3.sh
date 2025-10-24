#!/bin/bash
###
# @Author: Logan.Li
# @Gitee: https://gitee.com/attacker
# @email: admin@attacker.club
# @Date: 2022-11-10 14:19:49
# @LastEditTime: 2025-10-20 23:02:49
# @Description: Python3源码编译安装脚本
# @支持系统: RHEL/CentOS/Rocky/AlmaLinux/Amazon Linux 2/Amazon Linux 2023/Debian/Ubuntu
###
# curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/python3.sh |bash

# 判断是否为中国地区
is_china() {
    if [[ $(curl -sSL https://ipapi.co/country/) = "CN" ]]; then
        return 0
    else
        return 1
    fi
}

# 根据地区选择镜像源
select_country() {
    if is_china; then
        echo "检测在中国地区，将使用国内镜像源。"
        # 定义国内多个镜像源（按优先级排序）
        china_mirrors=(
            "https://repo.huaweicloud.com/python"
            "https://mirrors.aliyun.com/python-release/source"
            "https://mirrors.tuna.tsinghua.edu.cn/python"
            "https://mirrors.ustc.edu.cn/python"
            "https://www.python.org/ftp/python"
        )
        python_repositories=("${china_mirrors[@]}")
    else
        echo "检测不在中国地区，将使用官方镜像源。"
        python_repositories=("https://www.python.org/ftp/python")
    fi
}

# 定义要查询的网站列表以获取Python最新版本
websites=(
    "https://docs.python.org/3/"
    "https://python.p2hp.com/"
)

# 初始化最新版本号变量
latest_version=""

# 查询并设置最新版本号
for url in "${websites[@]}"; do
    response=$(curl -sL "$url")
    version=$(echo "$response" | grep -oP "Python [0-9]+\.[0-9]+\.[0-9]+" | head -n 1 | awk '{print $2}')
    if [ -n "$version" ]; then
        latest_version="$version"
        echo "查询:$url 版本号: $latest_version"
        break
    fi
done

# 检测并安装编译依赖（仅安装系统库，不安装Python相关包）
detect_and_install_deps() {
    if command -v apt &> /dev/null; then
        # Debian/Ubuntu系列 - 仅安装编译所需的开发库
        echo "检测到APT包管理器（Debian/Ubuntu系统）"
        apt update
        apt install -y build-essential gcc make wget \
            libffi-dev libssl-dev zlib1g-dev \
            libbz2-dev libreadline-dev libsqlite3-dev \
            libncurses5-dev libncursesw5-dev \
            xz-utils tk-dev libxml2-dev libxslt-dev \
            liblzma-dev libgdbm-dev libnss3-dev \
            libldap2-dev libsasl2-dev \
            libjpeg-dev libpng-dev libtiff-dev libwebp-dev
    elif command -v yum &> /dev/null; then
        # RHEL/CentOS/Rocky/AlmaLinux/Amazon Linux系列 - 仅安装编译所需的开发库
        echo "检测到YUM/DNF包管理器（RHEL/CentOS/Rocky/AlmaLinux/Amazon Linux系统）"
        
        # 检测系统版本，针对性安装EPEL和OpenSSL
        if [ -f /etc/os-release ]; then
            . /etc/os-release
            echo "系统: $NAME $VERSION_ID"
            
            # CentOS/RHEL 7需要特殊处理OpenSSL
            if [[ "$VERSION_ID" =~ ^7 ]]; then
                echo "检测到CentOS/RHEL 7，安装EPEL和OpenSSL 1.1..."
                yum install -y epel-release
                yum install -y openssl11 openssl11-devel
            fi
        fi
        
        yum install -y gcc make gcc-c++ wget \
            libffi-devel openssl-devel zlib-devel \
            bzip2-devel readline-devel sqlite-devel \
            ncurses-devel xz-devel tk-devel \
            libxml2-devel libxslt-devel gdbm-devel \
            openldap-devel cyrus-sasl-devel \
            libjpeg-devel libpng-devel libtiff-devel libwebp-devel
    else
        echo "错误：无法识别系统包管理器（仅支持APT或YUM/DNF）"
        echo "支持的系统：RHEL/CentOS/Rocky/AlmaLinux/Amazon Linux/Debian/Ubuntu"
        exit 1
    fi
}

# 主程序
if [ -d "/usr/local/python3" ]; then
    echo "检测到python3已安装"
else
    detect_and_install_deps

    if [ ! -f "Python-$latest_version.tar.xz" ]; then
        select_country
        
        # 尝试从多个镜像源下载
        download_success=false
        for mirror in "${python_repositories[@]}"; do
            echo "尝试从镜像源下载: $mirror"
            wget -c "$mirror/$latest_version/Python-$latest_version.tar.xz"
            if [ $? -eq 0 ]; then
                echo "下载成功！"
                download_success=true
                break
            else
                echo "从 $mirror 下载失败，尝试下一个镜像源..."
                rm -f "Python-$latest_version.tar.xz"  # 清理可能的不完整文件
            fi
        done
        
        if [ "$download_success" = false ]; then
            echo "所有镜像源下载失败！请检查网络或手动下载 Python-$latest_version.tar.xz"
            exit 1
        fi
    fi

    tar xf "Python-$latest_version.tar.xz"
    cd "Python-$latest_version"
    
    # 配置编译选项（针对不同系统的OpenSSL支持）
    if command -v yum &> /dev/null; then
        # RHEL/CentOS/Rocky/AlmaLinux/Amazon Linux系统
        if [ -d "/usr/include/openssl11" ] || [ -d "/usr/lib64/openssl11" ]; then
            echo "检测到OpenSSL 1.1（CentOS/RHEL 7），配置Python使用OpenSSL 1.1编译..."
            export CFLAGS="-I/usr/include/openssl11 -fPIC"
            export LDFLAGS="-L/usr/lib64/openssl11 -Wl,-rpath,/usr/lib64/openssl11"
            ./configure --prefix=/usr/local/python3 \
                --with-openssl=/usr \
                --with-openssl-rpath=auto \
                --without-pymalloc \
                --disable-optimizations \
                --disable-shared
        else
            echo "使用系统默认OpenSSL编译（Rocky/AlmaLinux/Amazon Linux）..."
            ./configure --prefix=/usr/local/python3 \
                --without-pymalloc \
                --disable-optimizations \
                --disable-shared
        fi
    else
        # Debian/Ubuntu系统
        echo "配置Python编译（Debian/Ubuntu）..."
        ./configure --prefix=/usr/local/python3 \
            --without-pymalloc \
            --disable-optimizations \
            --disable-shared
    fi
    
    # 编译Python（添加错误处理）
    echo "开始编译Python..."
    if ! make -j $(nproc 2>/dev/null || echo 2) 2>&1 | tee make.log; then
        echo "编译失败，查看详细错误信息:"
        tail -20 make.log
        echo "尝试使用单线程编译..."
        make clean
        if ! make 2>&1 | tee make.log; then
            echo "单线程编译也失败了，请检查系统依赖"
            tail -20 make.log
            exit 1
        fi
    fi
    
    # 安装Python
    echo "安装Python..."
    make install
    cd ..

    # 清理旧链接，创建新链接
    rm -f /usr/local/bin/python3 /usr/bin/python3 /usr/local/bin/pip3
    ln -s /usr/local/python3/bin/python3 /usr/local/bin/python3
    ln -s /usr/local/python3/bin/pip3 /usr/local/bin/pip3
fi

# 清理临时文件
rm -rf "Python-$latest_version" "__pycache__"