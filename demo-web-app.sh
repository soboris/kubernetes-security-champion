kubectl create namespace web-app && \
kubectl run frontend --image=nginx --labels=tier=frontend -n web-app && \
kubectl run backend --image=bitnami/tomcat --labels=tier=backend -n web-app --env="ALLOW_EMPTY_PASSWORD=yes" && \
kubectl run database --image=postgres:13 --labels=tier=database -n web-app --env="POSTGRES_DB=myapp" --env="POSTGRES_USER=appuser" --env="POSTGRES_PASSWORD=securepassword" && \
kubectl expose pod frontend --port=80 --target-port=80 -n web-app && \
kubectl expose pod backend --port=80 --target-port=8080 -n web-app && \
kubectl expose pod database --port=5432 --target-port=5432 -n web-app && \
kubectl create ingress web-app-ingress -n web-app --rule="/=frontend:80"

# kubectl apply -f ingress-nginx.yaml && \
# kubectl wait pod --namespace ingress-nginx --for=condition=ready --selector=app.kubernetes.io/component=controller --timeout=300s && \
# kubectl port-forward -n ingress-nginx svc/ingress-nginx-controller 80:80
