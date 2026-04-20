helm upgrade cilium cilium/cilium -n kube-system --reuse-values \
  --version 1.19.0 \
  --set encryption.enabled=true \
  --set encryption.type=wireguard \
  --set authentication.enabled=true \
  --set authentication.mutual.spire.enabled=true \
  --set authentication.mutual.spire.install.enabled=true \
  --force-conflicts

kubectl rollout restart ds/cilium -n kube-system
cilium status --wait

echo && echo "Checking encryption status..."
cilium encryption status

echo && echo "Checking SPIRE running status..."
kubectl get daemonset -n cilium-spire spire-agent
kubectl get pods -n cilium-spire

echo && echo "Checking SPIFFE identity assigned to Cilium agent..."
kubectl exec -n kube-system \
$(kubectl get pods -n kube-system -l k8s-app=cilium -o jsonpath='{.items[0].metadata.name}') -- \
cilium debuginfo | grep -i spiffe

echo && echo "Checking SPIFFE identities assigned to pods..."
kubectl exec -n cilium-spire spire-server-0 -- /opt/spire/bin/spire-server entry show

kubectl apply -f mtls-networkpolicy.yaml

kubectl apply -f mtls-test.yaml

kubectl wait deploy/mtls-test-client --namespace default \
  --for=condition=available \
  --timeout=60s
kubectl wait deploy/mtls-test-server --namespace default \
  --for=condition=available \
  --timeout=60s

echo && echo "Running tcpdump on server node..."
SERVER_NODE=$(kubectl get pod -l app=mtls-test-server -o jsonpath='{.items[0].spec.nodeName}')
CLIENT_NODE=$(kubectl get pod -l app=mtls-test-client -o jsonpath='{.items[0].spec.nodeName}')
CLIENT_NODE_IP=$(kubectl get node $CLIENT_NODE -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
kubectl debug -it node/$SERVER_NODE --image=nicolaka/netshoot --profile=general -- \
  tcpdump -i eth0 -A udp and host $CLIENT_NODE_IP

exit 0

# Open a new terminal and run:
kubectl exec deploy/mtls-test-client -- curl -s http://mtls-test-server/get | head -5
