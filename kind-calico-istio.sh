kind create cluster --config ~/kind-config-no-cni.yaml
kubectl apply -f ~/calico.yaml
kubectl wait --namespace calico-system \
  --for=condition=ready pod \
  --selector=k8s-app=calico-node \
  --tiimeout=180s
kubectl label namespace default istio-injection=enabled
istioctl install --set profile=default -y
