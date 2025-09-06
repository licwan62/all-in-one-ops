'''
Author: Logan.Li
Gitee: https://gitee.com/attacker
email: admin@attacker.club
Date: 2025-09-06 10:15:35
LastEditTime: 2025-09-06 10:20:32
Description: AWS 账单费用查询和通知脚本，支持飞书和钉钉推送
'''
import boto3
import requests
import argparse
import sys
from datetime import datetime, timedelta, timezone


def get_aws_cost_data(access_key, secret_key, region='us-east-1'):
    """获取 AWS 费用数据"""
    try:
        # 使用传入的 AK/SK 创建客户端
        client = boto3.client(
            'ce',
            aws_access_key_id=access_key,
            aws_secret_access_key=secret_key,
            region_name=region
        )
        
        # 使用 UTC 时间获取日期范围
        # AWS Cost Explorer API 使用左闭右开区间 [start_date, end_date)
        # 要获取昨天完整一天的费用，需要设置：
        # start_date = 昨天日期，end_date = 今天日期
        utc_now = datetime.now(timezone.utc)
        yesterday = utc_now - timedelta(days=1)
        start_date = yesterday.strftime('%Y-%m-%d')  # 昨天 00:00:00
        end_date = utc_now.strftime('%Y-%m-%d')      # 今天 00:00:00
        
        response = client.get_cost_and_usage(
            TimePeriod={
                'Start': start_date,
                'End': end_date
            },
            Granularity='DAILY',
            Metrics=['UnblendedCost'],
            GroupBy=[
                {'Type': 'DIMENSION', 'Key': 'SERVICE'}
            ]
        )
        
        # 提取并处理费用数据
        cost_data = []
        for group in response['ResultsByTime'][0].get('Groups', []):
            service = group['Keys'][0]
            amount = float(group['Metrics']['UnblendedCost']['Amount'])
            cost_data.append({'service': service, 'amount': amount})
        
        # 按金额降序排序
        sorted_cost_data = sorted(cost_data, key=lambda x: x['amount'], reverse=True)
        
        # 计算总费用
        total_cost = sum(item['amount'] for item in sorted_cost_data)
        
        return sorted_cost_data, total_cost, start_date
        
    except Exception as e:
        print(f"获取 AWS 费用数据失败: {str(e)}")
        return None, None, None


def print_cost_summary(cost_data, total_cost, date, cloud_provider="AWS"):
    """在终端输出费用汇总信息"""
    print("\n" + "="*60)
    print(f"📊 {cloud_provider} 每日费用报告 ({date})")
    print("="*60)
    
    if cost_data:
        print(f"\n💰 服务费用明细 (共 {len(cost_data)} 项):")
        print("-" * 60)
        
        # 按费用从高到低显示
        for i, item in enumerate(cost_data, 1):
            service_name = item['service']
            amount = item['amount']
            currency = "USD" if cloud_provider == "AWS" else "CNY"
            symbol = "$" if cloud_provider == "AWS" else "¥"
            
            # 截断过长的服务名
            if len(service_name) > 45:
                service_name = service_name[:42] + "..."
            
            print(f"{i:2d}. {service_name:<45} {symbol}{amount:>8.2f} {currency}")
        
        print("-" * 60)
        currency = "USD" if cloud_provider == "AWS" else "CNY"
        symbol = "$" if cloud_provider == "AWS" else "¥"
        print(f"📈 昨日总费用: {symbol}{total_cost:.2f} {currency}")
    else:
        print("\n✅ 昨日无费用产生")
    
    print("="*60 + "\n")


def send_feishu_notification(webhook_url, cost_data, total_cost, date):
    """发送飞书通知"""
    # 构建消息内容
    content_lines = [f"**{item['service']}**: ${item['amount']:.2f}" for item in cost_data]
    content_text = "\n".join(content_lines) if content_lines else "昨日无费用产生"
    
    card_data = {
        "msg_type": "interactive",
        "card": {
            "header": {
                "title": {
                    "tag": "plain_text",
                    "content": f"AWS每日费用报告 ({date})"
                },
                "template": "blue"  # 标题栏颜色
            },
            "elements": [
                {
                    "tag": "div",
                    "text": {
                        "tag": "lark_md",
                        "content": content_text
                    }
                },
                {
                    "tag": "hr"  # 分隔线
                },
                {
                    "tag": "note",
                    "elements": [
                        {
                            "tag": "plain_text",
                            "content": f"昨日总费用: ${total_cost:.2f} USD"
                        }
                    ]
                }
            ]
        }
    }
    
    # 发送请求
    try:
        response = requests.post(webhook_url, json=card_data)
        response.raise_for_status()
        print("通知已成功发送至飞书")
        return True
    except Exception as e:
        print(f"发送飞书通知时出错: {str(e)}")
        return False


def send_dingding_notification(webhook_url, cost_data, total_cost, date):
    """发送钉钉通知"""
    # 构建消息内容，钉钉 Markdown 需要正确的换行格式
    if cost_data:
        content_lines = []
        for item in cost_data:
            # 每个服务费用单独一行，使用 - 列表格式
            content_lines.append(f"- **{item['service']}**: ${item['amount']:.2f}")
        content_text = "\n".join(content_lines)
    else:
        content_text = "- 昨日无费用产生"
    
    # 钉钉 Markdown 格式消息，使用正确的换行和格式
    markdown_text = f"""## AWS每日费用报告 ({date})

### 服务费用明细
{content_text}

### 费用汇总
**昨日总费用: ${total_cost:.2f} USD**"""
    
    message_data = {
        "msgtype": "markdown",
        "markdown": {
            "title": f"AWS每日费用报告 ({date})",
            "text": markdown_text
        }
    }
    
    # 发送请求
    try:
        response = requests.post(webhook_url, json=message_data)
        response.raise_for_status()
        print("通知已成功发送至钉钉")
        return True
    except Exception as e:
        print(f"发送钉钉通知时出错: {str(e)}")
        return False


def main():
    """主函数"""
    parser = argparse.ArgumentParser(description='AWS 账单费用查询脚本')
    parser.add_argument('--ak', '--access-key', required=True, help='AWS Access Key ID')
    parser.add_argument('--sk', '--secret-key', required=True, help='AWS Secret Access Key')
    parser.add_argument('--region', default='us-east-1', help='AWS 区域 (默认: us-east-1)')
    parser.add_argument('--feishu', help='飞书 Webhook URL')
    parser.add_argument('--dingding', help='钉钉 Webhook URL')
    
    args = parser.parse_args()
    
    # 检查是否至少指定了一个通知平台
    if not args.feishu and not args.dingding:
        print("错误: 请至少指定一个通知平台 (--feishu 或 --dingding)")
        sys.exit(1)
    
    # 获取 AWS 费用数据
    print("正在获取 AWS 费用数据...")
    cost_data, total_cost, date = get_aws_cost_data(args.ak, args.sk, args.region)
    
    if cost_data is None:
        print("获取费用数据失败，退出程序")
        sys.exit(1)
    
    print(f"获取到 {len(cost_data)} 项服务费用数据，总费用: ${total_cost:.2f} USD")
    
    # 在终端输出费用明细
    print_cost_summary(cost_data, total_cost, date, "AWS")
    
    # 发送通知
    success_count = 0
    
    if args.feishu:
        print("正在发送飞书通知...")
        if send_feishu_notification(args.feishu, cost_data, total_cost, date):
            success_count += 1
    
    if args.dingding:
        print("正在发送钉钉通知...")
        if send_dingding_notification(args.dingding, cost_data, total_cost, date):
            success_count += 1
    
    total_platforms = (1 if args.feishu else 0) + (1 if args.dingding else 0)
    print(f"通知发送完成: {success_count}/{total_platforms} 个平台发送成功")


if __name__ == "__main__":
    main()