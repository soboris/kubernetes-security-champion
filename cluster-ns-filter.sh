set -e

kubectl label namespace dev-team monitoring=enabled
kubectl label namespace prod-team monitoring=enabled

docker build -f cluster-ns-filter-Dockerfile -t cluster-ns-filter:latest .
kind load docker-image cluster-ns-filter:latest

kubectl delete pod cluster-ns-filter -n monitoring --ignore-not-found
kubectl apply -f cluster-ns-filter.yaml

kubectl wait pod/cluster-ns-filter -n monitoring --for=jsonpath='{.status.phase}'=Succeeded --timeout=60s
kubectl logs cluster-ns-filter -n monitoring
