
docker run --restart=always --network host \
-d -v /etc/frps.ini:/etc/frp/frps.ini --name frps lghost/frps:0.48 

docker run --restart=always --network host \
-d -v /etc/frpc.ini:/etc/frp/frpc.ini --name frpc lghost/frpc:0.48 