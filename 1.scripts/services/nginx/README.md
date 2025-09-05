# Nginx代理配置说明

## 概述
本目录包含Jenkins和Nacos服务的Nginx反向代理配置文件。

## 配置文件

### 1. jenkins.conf
- **用途**: Jenkins CI/CD服务的Nginx HTTP代理
- **默认端口**: 8080 (后端) -> 80 (前端HTTP)
- **功能**: 负载均衡、WebSocket支持、静态资源缓存

### 2. nacos.conf  
- **用途**: Nacos配置中心的Nginx HTTP代理
- **默认端口**: 8848 (后端) -> 80 (前端HTTP)
- **功能**: API代理、静态资源缓存、健康检查

## 部署步骤

### 1. 复制配置文件
```bash
# 复制到Nginx配置目录
sudo cp jenkins.conf /etc/nginx/sites-available/
sudo cp nacos.conf /etc/nginx/sites-available/

# 创建软链接启用配置
sudo ln -s /etc/nginx/sites-available/jenkins.conf /etc/nginx/sites-enabled/
sudo ln -s /etc/nginx/sites-available/nacos.conf /etc/nginx/sites-enabled/
```

### 2. 修改域名配置
编辑配置文件，替换以下域名为你的实际域名：
- `jenkins.yourdomain.com` -> 你的Jenkins域名
- `nacos.yourdomain.com` -> 你的Nacos域名

### 3. SSL证书配置
```bash
# 创建SSL证书目录
sudo mkdir -p /etc/nginx/ssl

# 生成自签名证书（测试用）
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/nginx/ssl/jenkins.key \
    -out /etc/nginx/ssl/jenkins.crt

sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/nginx/ssl/nacos.key \
    -out /etc/nginx/ssl/nacos.crt

# 或者使用Let's Encrypt证书
# sudo certbot --nginx -d jenkins.yourdomain.com
# sudo certbot --nginx -d nacos.yourdomain.com
```

### 4. 测试和重载配置
```bash
# 测试Nginx配置
sudo nginx -t

# 重载Nginx配置
sudo systemctl reload nginx

# 查看Nginx状态
sudo systemctl status nginx
```

## 配置说明

### Jenkins配置特点
- **SSL重定向**: HTTP自动跳转到HTTPS
- **WebSocket支持**: 支持Jenkins实时日志
- **文件上传**: 最大100MB文件上传
- **CLI支持**: Jenkins命令行接口代理
- **静态资源缓存**: 1年缓存期

### Nacos配置特点
- **API代理**: 专门的API路径代理
- **控制台代理**: Web管理界面代理
- **健康检查**: 独立的健康检查端点
- **静态资源缓存**: 7天缓存期
- **负载均衡**: 支持多实例部署

## 安全配置

### 安全头设置
- `X-Frame-Options`: 防止点击劫持
- `X-Content-Type-Options`: 防止MIME类型嗅探
- `X-XSS-Protection`: XSS保护

### SSL配置
- 支持TLS 1.2和1.3
- 使用现代加密套件
- 禁用不安全的SSL协议

## 监控和日志

### 日志文件位置
- Jenkins访问日志: `/var/log/nginx/jenkins_access.log`
- Jenkins错误日志: `/var/log/nginx/jenkins_error.log`
- Nacos访问日志: `/var/log/nginx/nacos_access.log`
- Nacos错误日志: `/var/log/nginx/nacos_error.log`

### 日志轮转
```bash
# 配置logrotate
sudo vim /etc/logrotate.d/nginx-services

# 内容示例:
/var/log/nginx/*_access.log /var/log/nginx/*_error.log {
    daily
    missingok
    rotate 52
    compress
    delaycompress
    notifempty
    create 644 nginx nginx
    postrotate
        systemctl reload nginx
    endscript
}
```

## 故障排除

### 常见问题
1. **502 Bad Gateway**: 检查后端服务是否运行
2. **SSL证书错误**: 检查证书路径和权限
3. **超时错误**: 调整proxy_timeout设置
4. **文件上传失败**: 检查client_max_body_size设置

### 调试命令
```bash
# 检查端口占用
sudo netstat -tlnp | grep :8080
sudo netstat -tlnp | grep :8848

# 检查服务状态
sudo systemctl status jenkins
sudo systemctl status nacos

# 测试代理连接
curl -I http://localhost:8080
curl -I http://localhost:8848
```

## 性能优化

### 缓存配置
- 静态资源启用长期缓存
- API响应不缓存
- 启用gzip压缩

### 连接优化
- 启用HTTP/2
- 合理设置超时时间
- 配置适当的缓冲区大小

## 作者信息
- **作者**: Logan.Li
- **创建时间**: 2025-09-05
- **用途**: Jenkins和Nacos服务的Nginx反向代理配置
