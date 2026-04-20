#!/usr/bin/env bash
set -euo pipefail

if [[ ! -f ca.crt || ! -f tls.crt ]]; then
  openssl req -x509 -newkey rsa:4096 -keyout ca.key -out ca.crt -days 365 -nodes \
    -subj "/CN=admission-webhook-ca"

  openssl req -newkey rsa:4096 -keyout tls.key -out tls.csr -nodes \
    -subj "/CN=image-webhook.default.svc" \
    -addext "subjectAltName=DNS:image-webhook.default.svc,DNS:image-webhook.default.svc.cluster.local"

  openssl x509 -req -in tls.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
    -out tls.crt -days 365 \
    -extfile <(printf "[v3_req]\nsubjectAltName=DNS:image-webhook.default.svc,DNS:image-webhook.default.svc.cluster.local") \
    -extensions v3_req
fi

kubectl create secret tls image-webhook-tls --cert=tls.crt --key=tls.key --dry-run=client -o yaml | kubectl apply -f -

go mod init image-webhook && go mod tidy
docker build -f image-policy-Dockerfile -t image-webhook:latest .
kind load docker-image image-webhook:latest

CA_BUNDLE=$(base64 < ca.crt | tr -d '\n')
sed "s/CABUNDLE_PLACEHOLDER/${CA_BUNDLE}/" image-policy-webhook.yaml | kubectl apply -f -

echo "Webhook deployed."
