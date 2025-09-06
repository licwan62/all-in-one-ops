# 云费用查询脚本

Author: Logan.Li  
Email: admin@attacker.club  
Gitee: https://gitee.com/attacker

## 功能介绍

本目录包含两个云费用查询脚本，支持获取昨日费用数据并推送到飞书或钉钉：

- `aws-billing.py` - AWS 费用查询脚本
- `aliyun-billing.py` - 阿里云费用查询脚本

## 安装依赖

```bash
pip install -r requirements.txt
```

## 使用方法

### AWS 费用查询

```bash
# 发送到飞书
python aws-billing.py --ak YOUR_AWS_ACCESS_KEY --sk YOUR_AWS_SECRET_KEY --feishu "https://open.larksuite.com/open-apis/bot/v2/hook/YOUR_WEBHOOK"

# 发送到钉钉
python aws-billing.py --ak YOUR_AWS_ACCESS_KEY --sk YOUR_AWS_SECRET_KEY --dingding "https://oapi.dingtalk.com/robot/send?access_token=YOUR_TOKEN"

# 同时发送到飞书和钉钉
python aws-billing.py --ak YOUR_AWS_ACCESS_KEY --sk YOUR_AWS_SECRET_KEY --feishu "FEISHU_WEBHOOK" --dingding "DINGDING_WEBHOOK"

# 指定区域（默认 us-east-1）
python aws-billing.py --ak YOUR_AWS_ACCESS_KEY --sk YOUR_AWS_SECRET_KEY --region us-west-2 --feishu "FEISHU_WEBHOOK"
```

### 阿里云费用查询

```bash
# 发送到飞书
python aliyun-billing.py --ak YOUR_ALIYUN_ACCESS_KEY --sk YOUR_ALIYUN_SECRET_KEY --feishu "https://open.larksuite.com/open-apis/bot/v2/hook/YOUR_WEBHOOK"

# 发送到钉钉
python aliyun-billing.py --ak YOUR_ALIYUN_ACCESS_KEY --sk YOUR_ALIYUN_SECRET_KEY --dingding "https://oapi.dingtalk.com/robot/send?access_token=YOUR_TOKEN"

# 同时发送到飞书和钉钉
python aliyun-billing.py --ak YOUR_ALIYUN_ACCESS_KEY --sk YOUR_ALIYUN_SECRET_KEY --feishu "FEISHU_WEBHOOK" --dingding "DINGDING_WEBHOOK"

# 指定区域（默认 cn-hangzhou）
python aliyun-billing.py --ak YOUR_ALIYUN_ACCESS_KEY --sk YOUR_ALIYUN_SECRET_KEY --region cn-beijing --feishu "FEISHU_WEBHOOK"
```

## 参数说明

### 通用参数

- `--ak`, `--access-key`: 云服务商的 Access Key ID（必需）
- `--sk`, `--secret-key`: 云服务商的 Secret Access Key（必需）
- `--region`: 云服务商区域（可选）
- `--feishu`: 飞书 Webhook URL（可选）
- `--dingding`: 钉钉 Webhook URL（可选）

**注意**: 必须至少指定一个通知平台（--feishu 或 --dingding）

### AWS 默认区域
- `us-east-1` (默认)

### 阿里云默认区域
- `cn-hangzhou` (默认)

## 权限要求

### AWS 权限
脚本需要以下 AWS IAM 权限：
- `ce:GetCostAndUsage` - 获取费用和使用情况数据

### 阿里云权限
脚本需要以下阿里云 RAM 权限：
- `bss:QueryInstanceBill` - 查询实例账单

## 定时任务设置

可以使用 cron 设置定时任务，每天自动发送费用报告：

```bash
# 编辑 crontab
crontab -e

# 每天上午 9 点发送 AWS 费用报告
0 9 * * * /usr/bin/python3 /path/to/aws-billing.py --ak "YOUR_AK" --sk "YOUR_SK" --feishu "YOUR_WEBHOOK"

# 每天上午 9:05 发送阿里云费用报告
5 9 * * * /usr/bin/python3 /path/to/aliyun-billing.py --ak "YOUR_AK" --sk "YOUR_SK" --feishu "YOUR_WEBHOOK"
```

## 安全建议

1. **不要在脚本中硬编码密钥**：始终通过命令行参数传递
2. **使用环境变量**：可以将密钥存储在环境变量中
3. **最小权限原则**：只授予脚本必需的权限
4. **定期轮换密钥**：定期更新 Access Key

### 使用环境变量示例

```bash
# 设置环境变量
export AWS_ACCESS_KEY="your_aws_access_key"
export AWS_SECRET_KEY="your_aws_secret_key"
export ALIYUN_ACCESS_KEY="your_aliyun_access_key"
export ALIYUN_SECRET_KEY="your_aliyun_secret_key"
export FEISHU_WEBHOOK="your_feishu_webhook_url"

# 使用环境变量运行脚本
python aws-billing.py --ak "$AWS_ACCESS_KEY" --sk "$AWS_SECRET_KEY" --feishu "$FEISHU_WEBHOOK"
python aliyun-billing.py --ak "$ALIYUN_ACCESS_KEY" --sk "$ALIYUN_SECRET_KEY" --feishu "$FEISHU_WEBHOOK"
```

## 故障排除

### 常见错误

1. **权限不足**：检查 IAM/RAM 权限配置
2. **网络连接**：确保服务器可以访问云服务商 API 和 Webhook URL
3. **依赖缺失**：运行 `pip install -r requirements.txt` 安装依赖
4. **参数错误**：检查 Access Key、Secret Key 和区域设置