if [ -z "$1" ]; then
	echo "Usage: $0 namespace"
	exit 1
fi
kubectl get networkpolicy -n $1 -o jsonpath='{range .items[*]}{.metadata.name}{"\n PodSelector: "}{.spec.podSelector.matchLabels}{"\n Ingres Ports: "}{.spec.ingress[*].ports[*].port}{"\n Egres Ports: "}{.spec.egress[*].ports[*].port}{"\n\n"}{end}'
