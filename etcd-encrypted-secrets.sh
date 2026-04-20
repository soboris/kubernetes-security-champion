# kubectl create secret generic dummy-secret \
#   --from-literal=username=admin \
#   --from-literal=password=s3cr3t

USER=$(printf "%s\n" "admin" | base64)
PASS=$(printf "%s\n" "s3cr3t" | base64)

ETCD=$(kubectl get pods -n kube-system | grep etcd | awk '{print $1}')

cat << EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: dummy-secret
type: Opaque
data:
  username: "$USER"
  password: "$PASS"
EOF

echo && echo "Checking if secrets are encrypted..."
kubectl exec -n kube-system $ETCD -- \
  etcdctl \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  get /registry/secrets/default/dummy-secret | strings | grep k8s:enc

echo && echo "Printing secrets from etcd..."
kubectl get secret dummy-secret -o jsonpath='{.data.username}' | base64 -d
kubectl get secret dummy-secret -o jsonpath='{.data.password}' | base64 -d

kubectl apply -f etcd-secrets-test-pod.yaml
kubectl wait pod/secret-test-pod-vol --namespace default \
  --for=condition=ready \
  --timeout=120s
kubectl wait pod/secret-test-pod-env --namespace default \
  --for=condition=ready \
  --timeout=120s

echo && echo "Querying secret-test-pod-vol..."
kubectl exec secret-test-pod-vol -- cat /etc/secrets/username
kubectl exec secret-test-pod-vol -- cat /etc/secrets/password

echo && echo "Querying secret-test-pod-env..."
kubectl exec secret-test-pod-env -- bash -c \
'for p in $(ls /proc | grep -E "^[0-9]+$"); do \
[ "$(cat /proc/$p/comm 2> /dev/null)" = "bash" ] && \
cat /proc/$p/environ | tr "\0" "\n" | grep -iE "username|password"; \
done || true'

# kubectl exec -it secret-test-pod-env -- bash
# for p in $(ls /proc | grep -E "^[0-9]+$"); do
#   if [ "$(cat /proc/$p/comm 2> /dev/null)" = "bash" ]; then
#     cat /proc/$p/environ | tr "\0" "\n" | grep -iE "username|password"
#   fi
# done
