# echo "127.0.0.1 kind-registry" | sudo tee -a /etc/hosts 2>&1

if ! docker inspect kind-registry &> /dev/null; then
  docker run -d --restart=always -p 5001:5000 --name kind-registry registry:2
  docker network connect kind kind-registry 2> /dev/null || true
fi

docker pull busybox
docker tag busybox:latest localhost:5001/busybox:latest
docker push localhost:5001/busybox:latest
docker tag busybox:latest soboris/busybox:latest
docker push soboris/busybox:latest

echo "Signing image..."
cosign sign --key cosign.key soboris/busybox:latest
echo "Verifying image signature..."
cosign verify --key cosign.pub soboris/busybox:latest

curl http://localhost:5001/v2/busybox/tags/list
