set -e

USER_NAME="user"
USER_GROUP="staff"
NAMESPACE="dev-team"
TEMPDIR="$(pwd)/user-temp"
mkdir -p "$TEMPDIR"

docker cp kind-control-plane:/etc/kubernetes/pki/ca.crt "$TEMPDIR/"
docker cp kind-control-plane:/etc/kubernetes/pki/ca.key "$TEMPDIR/"

openssl genrsa -out "$TEMPDIR/${USER_NAME}.key" 2048
openssl req -new -key "$TEMPDIR/${USER_NAME}.key" -out "$TEMPDIR/${USER_NAME}.csr" -subj "/CN=${USER_NAME}"
openssl x509 -req -in "$TEMPDIR/${USER_NAME}.csr" -CA "$TEMPDIR/ca.crt" -CAkey "$TEMPDIR/ca.key" -CAcreateserial -out "$TEMPDIR/${USER_NAME}.crt" -days 365

CLUSTER_NAME=$(kubectl config current-context | xargs -I{} kubectl config view -o jsonpath='{.contexts[?(@.name=="{}")].context.cluster}')
CLUSTER_SERVER=$(kubectl config view -o jsonpath="{.clusters[?(@.name==\"$CLUSTER_NAME\")].cluster.server}")

USER_KUBECONFIG="$TEMPDIR/${USER_NAME}.kubeconfig"
kubectl config set-cluster "$CLUSTER_NAME" \
  --server="$CLUSTER_SERVER" \
  --certificate-authority="$TEMPDIR/ca.crt" \
  --embed-certs=true \
  --kubeconfig="$USER_KUBECONFIG"

kubectl config set-credentials "$USER_NAME" \
  --client-certificate="$TEMPDIR/${USER_NAME}.crt" \
  --client-key="$TEMPDIR/${USER_NAME}.key" \
  --embed-certs=true \
  --kubeconfig="$USER_KUBECONFIG"

kubectl config set-context "${USER_NAME}-context" \
  --cluster="$CLUSTER_NAME" \
  --user="$USER_NAME" \
  --namespace="$NAMESPACE" \
  --kubeconfig="$USER_KUBECONFIG"

kubectl config use-context "${USER_NAME}-context" --kubeconfig="$USER_KUBECONFIG"

mkdir -p "/Users/$USER_NAME/.kube"
mv "$TEMPDIR/${USER_NAME}.kubeconfig" "/Users/$USER_NAME/.kube/config"
mv "$TEMPDIR/${USER_NAME}".* "/Users/$USER_NAME/.kube"
chown -R "$USER_NAME":"$USER_GROUP" "/Users/$USER_NAME/.kube"
