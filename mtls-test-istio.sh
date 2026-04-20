kubectl apply -f mtls-strict.yaml
kubectl apply -f mtls-test.yaml

kubectl wait deploy/mtls-test-client --namespace default \
  --for=condition=available \
  --timeout=60s
kubectl wait deploy/mtls-test-server --namespace default \
  --for=condition=available \
  --timeout=60s

echo && echo "Checking istio injection on client..."
istioctl x check-inject deploy/mtls-test-client -n default
echo && echo "Checking istio injection on server..."
istioctl x check-inject deploy/mtls-test-server -n default

echo && echo "Checking client certificate..."
istioctl proxy-config secret deploy/mtls-test-client
echo && echo "Checking server certificate..."
istioctl proxy-config secret deploy/mtls-test-server

echo && echo "Running connection check..."
kubectl exec deploy/mtls-test-client -c istio-proxy -- \
  openssl s_client -connect mtls-test-server:80 2> /dev/null | \
  openssl x509 -noout -text | grep -E "Subject|Issuer|URI"

echo && echo "Running tcpdump on server pod..."
POD=$(kubectl get pod -l app=mtls-test-server -o jsonpath='{.items[0].metadata.name}')
kubectl debug -it $POD --image=nicolaka/netshoot --profile=general -- tcpdump -i eth0 -A port 80

exit 0

# Open a new terminal and run:
kubectl exec deploy/mtls-test-client -- curl -s http://mtls-test-server/get | head -5
