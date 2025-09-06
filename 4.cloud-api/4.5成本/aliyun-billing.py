'''
Author: Logan.Li
Gitee: https://gitee.com/attacker
email: admin@attacker.club
Date: 2025-09-06 10:20:59
LastEditTime: 2025-09-06 10:20:59
Description: 阿里云账单费用查询和通知脚本，支持飞书和钉钉推送
'''
import json
import requests
import argparse
import sys
from datetime import datetime, timedelta
from alibabacloud_bssopenapi20171214.client import Client as BssOpenApiClient
from alibabacloud_tea_openapi import models as open_api_models
from alibabacloud_bssopenapi20171214 import models as bss_open_api_models


def get_aliyun_cost_data(access_key, secret_key, region='cn-hangzhou'):
    """获取阿里云费用数据"""
    try:
        # 配置阿里云客户端
        config = open_api_models.Config(
            access_key_id=access_key,
            access_key_secret=secret_key,
            endpoint=f'business.{region}.aliyuncs.com'
        )
        client = BssOpenApiClient(config)
        
        # 获取昨天的日期
        # 阿里云账单 API 使用 billing_date 参数指定具体日期
        # 获取昨天完整一天（00:00:00 - 23:59:59）的费用数据
        yesterday = datetime.now() - timedelta(days=1)
        billing_date = yesterday.strftime('%Y-%m-%d')
        
        # 查询账单详情
        request = bss_open_api_models.QueryInstanceBillRequest(
            billing_cycle=yesterday.strftime('%Y-%m'),
            billing_date=billing_date,
            granularity='DAILY',
            is_billing_item=True,
            max_results=1000
        )
        
        response = client.query_instance_bill(request)
        
        if not response.body.success:
            print(f"查询阿里云费用失败: {response.body.message}")
            return None, None, None
        
        # 处理费用数据，按产品聚合
        cost_data = {}
        total_cost = 0.0
        
        if response.body.data and response.body.data.items:
            for item in response.body.data.items:
                if item.pretax_amount:
                    amount = float(item.pretax_amount)
                    product_name = item.product_name or '未知产品'
                    
                    if product_name in cost_data:
                        cost_data[product_name] += amount
                    else:
                        cost_data[product_name] = amount
                    
                    total_cost += amount
        
        # 转换为列表格式并按金额降序排序
        sorted_cost_data = [
            {'service': service, 'amount': amount}
            for service, amount in cost_data.items()
        ]
        sorted_cost_data = sorted(sorted_cost_data, key=lambda x: x['amount'], reverse=True)
        
        return sorted_cost_data, total_cost, billing_date
        
    except Exception as e:
        print(f"获取阿里云费用数据失败: {str(e)}")
        return None, None, None


def print_cost_summary(cost_data, total_cost, date, cloud_provider="阿里云"):
    """在终端输出费用汇总信息"""
    print("\n" + "="*60)
    print(f"📊 {cloud_provider} 每日费用报告 ({date})")
    print("="*60)
    
    if cost_data:
        print(f"\n💰 产品费用明细 (共 {len(cost_data)} 项):")
        print("-" * 60)
        
        # 按费用从高到低显示
        for i, item in enumerate(cost_data, 1):
            service_name = item['service']
            amount = item['amount']
            currency = "CNY"
            symbol = "¥"
            
            # 截断过长的产品名
            if len(service_name) > 45:
                service_name = service_name[:42] + "..."
            
            print(f"{i:2d}. {service_name:<45} {symbol}{amount:>8.2f} {currency}")
        
        print("-" * 60)
        print(f"📈 昨日总费用: ¥{total_cost:.2f} CNY")
    else:
        print("\n✅ 昨日无费用产生")
    
    print("="*60 + "\n")


def send_feishu_notification(webhook_url, cost_data, total_cost, date):
    """发送飞书通知"""
    # 构建消息内容
    content_lines = [f"**{item['service']}**: ¥{item['amount']:.2f}" for item in cost_data]
    content_text = "\n".join(content_lines) if content_lines else "昨日无费用产生"
    
    card_data = {
        "msg_type": "interactive",
        "card": {
            "header": {
                "title": {
                    "tag": "plain_text",
                    "content": f"阿里云每日费用报告 ({date})"
                },
                "template": "green"  # 标题栏颜色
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
                            "content": f"昨日总费用: ¥{total_cost:.2f} CNY"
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
            # 每个产品费用单独一行，使用 - 列表格式
            content_lines.append(f"- **{item['service']}**: ¥{item['amount']:.2f}")
        content_text = "\n".join(content_lines)
    else:
        content_text = "- 昨日无费用产生"
    
    # 钉钉 Markdown 格式消息，使用正确的换行和格式
    markdown_text = f"""## 阿里云每日费用报告 ({date})

### 产品费用明细
{content_text}

### 费用汇总
**昨日总费用: ¥{total_cost:.2f} CNY**"""
    
    message_data = {
        "msgtype": "markdown",
        "markdown": {
            "title": f"阿里云每日费用报告 ({date})",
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
    parser = argparse.ArgumentParser(description='阿里云账单费用查询和通知脚本')
    parser.add_argument('--ak', '--access-key', required=True, help='阿里云 Access Key ID')
    parser.add_argument('--sk', '--secret-key', required=True, help='阿里云 Secret Access Key')
    parser.add_argument('--region', default='cn-hangzhou', help='阿里云区域 (默认: cn-hangzhou)')
    parser.add_argument('--feishu', help='飞书 Webhook URL')
    parser.add_argument('--dingding', help='钉钉 Webhook URL')
    
    args = parser.parse_args()
    
    # 检查是否至少指定了一个通知平台
    if not args.feishu and not args.dingding:
        print("错误: 请至少指定一个通知平台 (--feishu 或 --dingding)")
        sys.exit(1)
    
    # 获取阿里云费用数据
    print("正在获取阿里云费用数据...")
    cost_data, total_cost, date = get_aliyun_cost_data(args.ak, args.sk, args.region)
    
    if cost_data is None:
        print("获取费用数据失败，退出程序")
        sys.exit(1)
    
    print(f"获取到 {len(cost_data)} 项产品费用数据，总费用: ¥{total_cost:.2f} CNY")
    
    # 在终端输出费用明细
    print_cost_summary(cost_data, total_cost, date, "阿里云")
    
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
