   96  2025-01-05 18:26:15 root sudo wget -O /etc/yum.repos.d/jenkins.repo     https://pkg.jenkins.io/redhat-stable/jenkins.repo
###
 # @Author: Logan.Li
 # @Gitee: https://gitee.com/attacker
 # @email: admin@attacker.club
 # @Date: 2025-09-05 01:15:45
 # @LastEditTime: 2025-09-05 01:17:26
 # @Description: 
### 
   97  2025-01-05 18:26:16 root sudo rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
   98  2025-01-05 18:26:42 root yum install fontconfig  jenkins -y