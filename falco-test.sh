if [ -z "$1" ]; then
  echo "Usage: $0 <setup|run>"
  exit 1
fi

if [ $1 = "setup" ]; then
  helm upgrade --install falco falcosecurity/falco \
    --namespace falco --create-namespace \
    --set driver.kind=modern_ebpf \
    -f falco-rules.yaml

  kubectl wait pods -l app.kubernetes.io/name=falco --namespace falco \
    --for=condition=ready \
    --timeout=60s

  FALCO_POD=$(kubectl get pods -n falco -l app.kubernetes.io/name=falco -o jsonpath='{.items[0].metadata.name}')
  kubectl logs "$FALCO_POD" -n falco | grep "custom-rules.yaml"
fi

if [ $1 = "run" ]; then
  API_SERVER_SVC_IP=$(kubectl get svc kubernetes -n default -o jsonpath='{.spec.clusterIP}')
  kubectl run falco-test-pod --image=alpine -n default \
    --overrides='{
      "spec": {
        "affinity": {
          "nodeAffinity": {
            "requiredDuringSchedulingIgnoredDuringExecution": {
              "nodeSelectorTerms": [{
                "matchExpressions": [{
                  "key": "kubernetes.io/hostname",
                  "operator": "In",
                  "values": ["kind-worker", "kind-worker2"]
                }]
              }]
            }
          }
        }
      }
    }' -- sleep infinity
  kubectl wait pod/falco-test-pod --namespace default \
    --for=condition=ready \
    --timeout=60s
  kubectl exec falco-test-pod -n default -- apk add wget
  kubectl exec falco-test-pod -n default -- wget --no-check-certificate https://$API_SERVER_SVC_IP:443 || true
  kubectl logs -l app.kubernetes.io/name=falco -n falco -c falco | grep -i warning
fi
