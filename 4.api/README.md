# Jenkins API 工具集

这个目录包含了与Jenkins交互的API工具脚本。

## 工具列表

### jenkins-batch-rename.py

批量重命名Jenkins jobs，可以去除指定的前缀（如test-）。

#### 功能特性

- ✅ 安全的参数化配置（支持环境变量和命令行参数）
- ✅ Dry-run模式预览操作
- ✅ 自定义前缀去除
- ✅ 完整的错误处理和验证
- ✅ 操作进度显示和结果统计

#### 使用方法

##### 1. 环境变量方式（推荐）

```bash
# 设置环境变量
export JENKINS_URL="http://jenkins.example.com/"
export JENKINS_USERNAME="your_username"  
export JENKINS_PASSWORD="your_password_or_token"

# 预览模式
python jenkins-batch-rename.py --show

# 执行重命名
python jenkins-batch-rename.py
```

##### 2. 命令行参数方式

```bash
# 预览模式
python jenkins-batch-rename.py \
  --url "http://jenkins.example.com/" \
  --username "your_username" \
  --password "your_password" \
  --show

# 执行重命名
python jenkins-batch-rename.py \
  --url "http://jenkins.example.com/" \
  --username "your_username" \
  --password "your_password"
```

##### 3. 混合方式

```bash
# 设置固定配置
export JENKINS_URL="http://jenkins.example.com/"

# 临时指定认证信息
python jenkins-batch-rename.py \
  --username "your_username" \
  --password "your_password"
```

#### 参数说明

| 参数 | 环境变量 | 说明 | 必需 |
|------|----------|------|------|
| `--url` | `JENKINS_URL` | Jenkins服务器URL | ✅ |
| `--username` | `JENKINS_USERNAME` | Jenkins用户名 | ✅ |
| `--password` | `JENKINS_PASSWORD` | Jenkins密码或API Token | ✅ |
| `--show` | - | 预览模式，不执行实际操作 | ❌ |
| `--prefix` | - | 要去除的前缀（默认: test-） | ❌ |

#### 安全注意事项

1. **优先使用环境变量**：避免在命令行中暴露敏感信息
2. **使用API Token**：推荐使用Jenkins API Token而不是密码
3. **先执行预览**：大批量操作前务必使用`--show`预览
4. **备份重要配置**：重命名操作不可逆，建议先备份

#### 示例输出

##### 1. 找到匹配jobs的情况

```bash
$ python jenkins-batch-rename.py --show

正在连接Jenkins服务器: http://jenkins.example.com/
用户名: your_username  
要去除的前缀: 'test-'
🔍 SHOW 模式 - 仅显示预览，不执行实际操作

找到 25 个以'test-'开头的jobs:
--------------------------------------------------------------------------------
  1. test-bos-admin                      -> bos-admin
  2. test-bos-server                     -> bos-server
  3. test-web-frontend                   -> web-frontend
  ...
--------------------------------------------------------------------------------

🔍 SHOW 完成 - 以上 25 个jobs将被重命名
如需执行实际操作，请去掉 --show 参数
```

##### 2. 没有找到匹配jobs的情况

```bash
$ python jenkins-batch-rename.py --url "http://jenkins.example.com/" --username "logan" --password "123456" --prefix "dev-" --show

正在连接Jenkins服务器: http://jenkins.example.com/
用户名: logan
要去除的前缀: 'dev-'
🔍 SHOW 模式 - 仅显示预览，不执行实际操作

✅ 没有找到以'dev-'开头的jobs
```

##### 3. 实际执行重命名

```bash
$ python jenkins-batch-rename.py

正在连接Jenkins服务器: http://jenkins.example.com/
用户名: your_username
要去除的前缀: 'test-'

找到 3 个以'test-'开头的jobs:
--------------------------------------------------------------------------------
  1. test-api-gateway                    -> api-gateway
  2. test-web-service                    -> web-service
  3. test-data-processor                 -> data-processor
--------------------------------------------------------------------------------

开始批量重命名 3 个jobs...
[1/3] test-api-gateway -> api-gateway
  ✅ 成功
[2/3] test-web-service -> web-service
  ✅ 成功
[3/3] test-data-processor -> data-processor
  ✅ 成功

============================================================
📊 批量重命名完成!
✅ 成功: 3 个
❌ 失败: 0 个
📁 总计: 3 个

🔍 验证结果...
重命名前: 3 个test-开头的jobs
重命名后: 0 个test-开头的jobs
成功重命名: 3 个jobs
🎉 所有test-前缀都已成功去除!
```

#### 依赖要求

```bash
pip install python-jenkins
```

#### 故障排除

1. **连接失败**：检查Jenkins URL、用户名、密码是否正确
2. **权限不足**：确保用户有足够权限管理Jenkins jobs
3. **API限制**：如果批量操作失败，可能需要降低并发频率

## 开发指南

### 添加新工具

1. 在此目录创建新的Python脚本
2. 遵循相同的参数化配置模式
3. 更新此README文档
4. 添加适当的错误处理和日志

### 代码规范

- 使用环境变量处理敏感信息
- 提供详细的帮助信息和示例
- 实现show模式用于安全预览
- 添加完整的错误处理和验证