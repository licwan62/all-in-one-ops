
#!/bin/bash
###
# @Author: Logan.Li
# @Gitee: https://gitee.com/attacker
# @email: admin@attacker.club
# @Date: 2025-09-25 17:57:23
# @LastEditTime: 2025-10-24 13:42:32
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
  swr.cn-east-2.myhuaweicloud.com/kuboard/kuboard-spray:latest-amd64
  # eipwork/kuboard-spray:latest-amd64
