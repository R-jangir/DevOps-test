
#!/bin/bash
APP_NAME=$1
PORT=$2
IMAGE=$3

docker rm -f $APP_NAME || true
docker run -d --restart always   -p ${PORT}:8080   --name ${APP_NAME}   ${IMAGE}
