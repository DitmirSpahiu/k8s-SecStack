# =====================================================================
# K8s-SecStack — Four-Layer Security Module for Kubernetes
# One-command deployment script (Windows / PowerShell)
#
# Deploys:
#   Layer 1 — Cilium      (network micro-segmentation, chaining mode)
#   Layer 2 — Falco       (runtime threat detection)
#   Layer 3 — Istio       (service mesh + strict mTLS)
#   Layer 4 — Prometheus + Grafana (observability)
#
# Prerequisites: kubectl, helm, cilium, istioctl in PATH; a reachable
# Kubernetes cluster (kubectl context already set).
# =====================================================================

$ErrorActionPreference = "Stop"

function Write-Step($n, $msg) {
    Write-Host "`n[$n] $msg" -ForegroundColor Yellow
}

Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "     K8s-SecStack Deployment Starting"          -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan

# --- Helm repositories ---
Write-Step "1/8" "Adding Helm repositories..."
helm repo add cilium https://helm.cilium.io/ | Out-Null
helm repo add falcosecurity https://falcosecurity.github.io/charts | Out-Null
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts | Out-Null
helm repo update | Out-Null

# --- Layer 4 first (monitoring): so ServiceMonitors exist before
#     other components try to register their metrics ---
Write-Step "2/8" "Installing Layer 4: Prometheus + Grafana (observability)..."
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack `
  --namespace monitoring --create-namespace `
  -f values/monitoring-values.yaml
Write-Host "    Waiting for monitoring stack..."
kubectl -n monitoring rollout status deployment/monitoring-grafana --timeout=300s

# --- Layer 1: Cilium ---
Write-Step "3/8" "Installing Layer 1: Cilium (micro-segmentation)..."
helm upgrade --install cilium cilium/cilium --version 1.16.5 `
  --namespace kube-system `
  -f values/cilium-values.yaml
Write-Host "    Waiting for Cilium to be ready..."
cilium status --wait

# --- Layer 2: Falco ---
Write-Step "4/8" "Installing Layer 2: Falco (runtime detection)..."
helm upgrade --install falco falcosecurity/falco `
  --namespace falco --create-namespace `
  -f values/falco-values.yaml

# --- Layer 3: Istio ---
Write-Step "5/8" "Installing Layer 3: Istio (service mesh + mTLS)..."
istioctl install --set profile=demo -y
kubectl label namespace default istio-injection=enabled --overwrite

# --- Demo application (Online Boutique) ---
Write-Step "6/8" "Deploying demo application (Online Boutique)..."
kubectl apply -f https://raw.githubusercontent.com/GoogleCloudPlatform/microservices-demo/main/release/kubernetes-manifests.yaml
Write-Host "    Waiting for application pods..."
kubectl wait --for=condition=ready pod --all -n default --timeout=300s 2>$null

# --- Network policies (the glue between layers) ---
# Order matters: DNS and control-plane access must be permitted before
# strict policies take full effect.
Write-Step "7/8" "Applying network policies and mTLS..."
kubectl apply -f policies/

# --- Grafana dashboard ---
Write-Host "    Importing Grafana dashboard..."
kubectl create configmap k8s-secstack-dashboard `
  --from-file=dashboards/k8s-secstack-dashboard.json `
  -n monitoring `
  --dry-run=client -o yaml | kubectl apply -f -
kubectl label configmap k8s-secstack-dashboard grafana_dashboard=1 -n monitoring --overwrite

# --- Restart workloads so they pick up the Istio sidecar ---
Write-Step "8/8" "Restarting workloads for Istio sidecar injection..."
kubectl rollout restart deployment -n default

Write-Host "`n==============================================" -ForegroundColor Green
Write-Host "     K8s-SecStack Deployed Successfully"         -ForegroundColor Green
Write-Host "==============================================" -ForegroundColor Green
Write-Host ""
Write-Host "Access Grafana:" -ForegroundColor Cyan
Write-Host "  kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80"
Write-Host "  http://localhost:3000  (admin / prom-operator)"
Write-Host ""
Write-Host "Access Hubble UI:" -ForegroundColor Cyan
Write-Host "  cilium hubble ui"
Write-Host ""
Write-Host "View Falco alerts:" -ForegroundColor Cyan
Write-Host "  kubectl logs -n falco -l app.kubernetes.io/name=falco --tail=50"
