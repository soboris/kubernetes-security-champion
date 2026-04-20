echo "Creating test pod in namespace with PSA Baseline profile enforced..."
kubectl apply -f psa-test.yaml && \
kubectl wait pod/psa-test-pod --namespace psa-ns \
  --for=condition=ready \
  --timeout=60s && \
echo "Enforcing Restricted PSA profile..." && \
kubectl label namespace psa-ns pod-security.kubernetes.io/enforce=restricted --overwrite=true && \
kubectl get pods -n psa-ns && \
echo "Deleting test pod..." && \
kubectl delete -f psa-test.yaml && \
echo "Attempting to recreate test pod..." && \
kubectl apply -f psa-test.yaml || \
echo "Creating secure pod..." && \
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: psa-secure-pod
  namespace: psa-ns
spec:
  containers:
  - name: psa-secure-container
    image: bitnami/nginx
    securityContext:
      privileged: false
      allowPrivilegeEscalation: false
      runAsNonRoot: true
      capabilities:
        drop:
        - ALL
      seccompProfile:
        type: RuntimeDefault
EOF
