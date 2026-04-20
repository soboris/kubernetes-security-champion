ARCH=$(uname -m)

for node in $(kubectl get nodes --no-headers -l '!node-role.kubernetes.io/control-plane' -o custom-columns=NAME:.metadata.name); do
  docker exec $node bash -c "
    curl -fsSL https://storage.googleapis.com/gvisor/releases/release/latest/$ARCH/runsc -o /usr/local/bin/runsc &&
    curl -fsSL https://storage.googleapis.com/gvisor/releases/release/latest/$ARCH/containerd-shim-runsc-v1 -o /usr/local/bin/containerd-shim-runsc-v1 &&
    chmod +x /usr/local/bin/runsc /usr/local/bin/containerd-shim-runsc-v1
  "
  docker exec $node bash -c "
    grep -q 'runtimes.runsc' /etc/containerd/config.toml || \
    printf '\n[plugins.\"io.containerd.grpc.v1.cri\".containerd.runtimes.runsc]\n  runtime_type = \"io.containerd.runsc.v1\"\n' >> /etc/containerd/config.toml
  "
  docker exec $node systemctl restart containerd
  docker exec $node journalctl -u containerd --no-pager | tail -5
done

kubectl apply -f gvisor-runsc.yaml
kubectl get runtimeclass
kubectl apply -f gvisor-pod.yaml
