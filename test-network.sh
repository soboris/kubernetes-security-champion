if [ -z "$1" ]; then
	echo "Usage: $0 namespace"
	exit 1
fi

echo && echo "Pinging backend from frontend" && echo && \
kubectl exec -n $1 frontend -- curl --max-time 3 backend

echo && echo "Pinging database from backend" && echo && \
kubectl exec -n $1 backend -- bash -c 'cat < /dev/null > /dev/tcp/database/5432' && echo "Success" || echo "Fail"

echo && echo "Pinging database from frontend" && echo && \
kubectl exec -n $1 frontend -- curl --max-time 3 -v telnet://database:5432 2>&1 | grep -i connected || echo "No connection"

echo && echo "Pinging backend from nowhere" && echo && \
kubectl run network-test-pod --image=nicolaka/netshoot -n $1 -- sleep 3600 && \
kubectl wait pod --namespace $1 \
  --for=condition=ready \
  --selector=run=network-test-pod \
  --timeout=180s && \
kubectl exec -n $1 network-test-pod -- curl --max-time 3 backend

echo && echo "Pinging database from nowhere" && echo && \
kubectl exec -n $1 network-test-pod -- curl --max-time 3 -v telnet://database:5432 2>&1 | grep -i established || echo "No connection"

echo && echo "Pinging database from netshoot at backend tier" && echo && \
kubectl label pod network-test-pod tier=backend -n $1 && \
kubectl exec -n $1 network-test-pod -- curl --max-time 3 -v telnet://database:5432 2>&1 | grep -i established || echo "No connection"

echo && sleep 3 && \
kubectl delete pod network-test-pod -n $1
