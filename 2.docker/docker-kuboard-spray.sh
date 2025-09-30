
#!/bin/bash
###
# @Author: Logan.Li
# @Gitee: https://gitee.com/attacker
# @email: admin@attacker.club
# @Date: 2025-09-25 17:57:23
# @LastEditTime: 2025-09-25 18:28:14
# @Description: 
# wget https://gitee.com/attacker/All-In-One-Ops/raw/master/2.docker/docker-kuboard-spray.sh
# bash docker-kuboard-spray.sh
###
docker run -d \
  --privileged \
  --restart=unless-stopped \
  --name=kuboard-spray \
  -p 81:80/tcp \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v ~/kuboard-spray-data:/data \
  eipwork/kuboard-spray:latest-amd64
  # 如果抓不到这个镜像，可以尝试一下这个备用地址（把最后一行替换掉）：
  # swr.cn-east-2.myhuaweicloud.com/kuboard/kuboard-spray:latest-amd64
