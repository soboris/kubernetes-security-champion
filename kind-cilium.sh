docker pull --platform linux/aarch64 quay.io/cilium/cilium:v1.19.0
docker pull --platform linux/amd64 quay.io/cilium/cilium:v1.19.0
kind create cluster --config ~/kind-config-no-cni.yaml
kind load docker-image quay.io/cilium/cilium:v1.19.0
cilium install --version v1.19.0
