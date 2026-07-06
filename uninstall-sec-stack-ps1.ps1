# =====================================================================
# K8s-SecStack — Uninstall Script (Windows / PowerShell)
# Removes all four layers and the demo application.
# =====================================================================

Write-Host "Removing K8s-SecStack..." -ForegroundColor Yellow

# Network policies and mTLS
kubectl delete -f policies/ --ignore-not-found

# Demo application
kubectl delete -f https://raw.githubusercontent.com/GoogleCloudPlatform/microservices-demo/main/release/kubernetes-manifests.yaml --ignore-not-found

# Dashboard
kubectl delete configmap k8s-secstack-dashboard -n monitoring --ignore-not-found

# Layers
helm uninstall falco -n falco 2>$null
helm uninstall monitoring -n monitoring 2>$null
istioctl uninstall --purge -y 2>$null
kubectl label namespace default istio-injection- 2>$null
# Note: Cilium is left in place by default, as removing the CNI from a
# running cluster is disruptive. To remove it: helm uninstall cilium -n kube-system

Write-Host "K8s-SecStack removed (Cilium left in place)." -ForegroundColor Green
