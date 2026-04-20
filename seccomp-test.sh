for node in $(kubectl get nodes --no-headers -l '!node-role.kubernetes.io/control-plane' -o custom-columns=NAME:.metadata.name); do
  docker exec $node mkdir -p /var/lib/kubelet/seccomp/profiles
  docker cp seccomp-profile.json $node:/var/lib/kubelet/seccomp/profiles/
done

kubectl apply -f seccomp-test.yaml

kubectl wait --for=condition=Ready pod/seccomp-unconfined-pod --timeout=60s
kubectl wait --for=jsonpath='{.status.phase}'=Failed pod/seccomp-test-pod --timeout=60s || true

for node in $(kubectl get nodes --no-headers -l '!node-role.kubernetes.io/control-plane' -o custom-columns=NAME:.metadata.name); do
  docker exec $node rm -f /var/lib/kubelet/seccomp/profiles/seccomp-profile.json
done
