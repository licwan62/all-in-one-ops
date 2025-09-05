# 创建脚本统一模板


1. 检查环境如果没有就执行1.scripts/env下环境依赖安装脚本，如jdk17.sh:

```bash
curl -s https://gitee.com/attacker/All-In-One-Ops/raw/master/1.scripts/env/jdk17.sh |bash
```

2. 输出格式:

```bash

function color_msg() {
    case "$1" in
    "error" | "red")
        echo -e "\e[1;31m$2\e[0m"
        ;;
    "warn" | "yellow")
        echo -e "\e[1;33m$2\e[0m"
        ;;
    "success" | "green")
        echo -e "\e[1;32m$2\e[0m"
        ;;
    "info" | "blue")
        echo -e "\e[1;34m$2\e[0m"
        ;;
    esac
}

# 日志输出记录执行和结束时间
LOG_FILE="mq.log"
exec > >(tee -a "$LOG_FILE") 2>&1
echo "脚本开始运行：$(date)"

```


3. 初始化信息，如果密码或者启动方式登信息:
```bash


```