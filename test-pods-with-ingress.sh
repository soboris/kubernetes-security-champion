kubectl apply -f ingress-nginx.yaml && \
kubectl wait pod --namespace ingress-nginx \
  --for=condition=ready \
  --selector=app.kubernetes.io/component=controller \
  --timeout=300s && \
kubectl apply -f test-pods.yaml
