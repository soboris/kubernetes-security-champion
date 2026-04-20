for node in $(kubectl get nodes -o name | sed 's|node/||'); do
  docker exec $node bash -c 'mkdir -p /etc/containerd/certs.d/kind-registry:5000 && cat > /etc/containerd/certs.d/kind-registry:5000/hosts.toml <<EOF
[host."http://kind-registry:5000"]
  capabilities = ["pull", "resolve"]
EOF
systemctl restart containerd'
  echo "Patched $node"
done

kubectl run good-pod-localhost --image=kind-registry:5000/busybox:latest --restart=Never -- sleep 3600 2>&1
kubectl run good-pod-soboris --image=soboris/busybox:latest --restart=Never -- sleep 3600 2>&1
kubectl run bad-pod --image=nginx:latest --restart=Never 2>&1
