docker build -f distroless-vs-scratch-Dockerfile --target distroless -t go-test-app:distroless .
kind load docker-image go-test-app:distroless

docker build -f distroless-vs-scratch-Dockerfile --target minimal -t go-test-app:scratch .
kind load docker-image go-test-app:scratch

kubectl delete pod go-test-app-distroless -n default --ignore-not-found
kubectl delete pod go-test-app-scratch -n default --ignore-not-found
kubectl apply -f distroless-vs-scratch.yaml

kubectl port-forward svc/go-test-app-distroless-service 8181:8181 &
PID=$! && echo "Port forwarding 8181:8181 PID: $PID"
kubectl port-forward svc/go-test-app-scratch-service 8282:8282 &
PID=$! && echo "Port forwarding 8282:8282 PID: $PID"
