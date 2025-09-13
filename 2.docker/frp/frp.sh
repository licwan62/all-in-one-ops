
###
# @Author: Logan.Li
# @Gitee: https://gitee.com/attacker
# @email: admin@attacker.club
# @Date: 2025-09-08 23:57:57
# @LastEditTime: 2025-09-13 14:24:15
# @Description: frp
###

# 服务端
docker run --restart=always --network host \
-d -v /etc/frps.ini:/etc/frp/frps.ini --name frps opsx-registry.cn-hangzhou.cr.aliyuncs.com/base/frps:0.48

#客户端
docker run --restart=always --network host \
-d -v /etc/frpc.ini:/etc/frp/frpc.ini --name frpc opsx-registry.cn-hangzhou.cr.aliyuncs.com/base/frpc:0.48
