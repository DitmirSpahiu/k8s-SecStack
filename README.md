# K8s-SecStack

A four-layer security module for Kubernetes clusters, combining network
micro-segmentation, runtime threat detection, service mesh encryption,
and observability into a single, deployable unit.

## Architecture

| Layer | Tool | Purpose |
|-------|------|---------|
| 1 — Network micro-segmentation | Cilium | Default-deny network policies, L7 enforcement, Hubble flow observability |
| 2 — Runtime threat detection | Falco | Syscall monitoring with custom Kubernetes rules |
| 3 — Service mesh & mTLS | Istio | Strict mutual TLS for all service-to-service traffic |
| 4 — Observability | Prometheus + Grafana | Consolidated metrics, dashboards, and alerting |

## Prerequisites

The following must be installed and available in your PATH:

- `kubectl`
- `helm`
- `cilium` (Cilium CLI)
- `istioctl` (Istio CLI)

A reachable Kubernetes cluster with your `kubectl` context already set.
Cilium is configured for **chaining mode over the AWS VPC CNI**, suitable
for Amazon EKS. For other environments, adjust `values/cilium-values.yaml`.

## Installation

A single command deploys all four layers, the demo application, the
network policies, and the Grafana dashboard:

```powershell
.\install-secstack.ps1
```

## Accessing the components

```powershell
# Grafana dashboard (admin / prom-operator)
kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80

# Hubble UI (network flow visibility)
cilium hubble ui

# Falco alerts
kubectl logs -n falco -l app.kubernetes.io/name=falco --tail=50
```

## Project structure

```
k8s-secstack/
├── install-secstack.ps1          Main one-command installer
├── uninstall-secstack.ps1        Removal script
├── values/
│   ├── cilium-values.yaml        Layer 1 configuration
│   ├── falco-values.yaml         Layer 2 configuration + custom rules
│   └── monitoring-values.yaml    Layer 4 configuration
├── policies/
│   ├── 01-default-deny.yaml      Zero Trust baseline
│   ├── 02-allow-dns.yaml         Permit DNS resolution
│   ├── 03-allow-istiod.yaml      Permit sidecar -> istiod
│   ├── 04-allow-prometheus.yaml  Permit metrics scraping
│   ├── 05-app-policies.yaml      Application micro-segmentation
│   └── 06-mtls-strict.yaml       Strict mTLS enforcement
└── dashboards/
    └── k8s-secstack-dashboard.json   Unified Grafana dashboard
```

## Design notes

A key principle behind the network policies is that a connection is only
permitted when **both** sides allow it: egress on the source pod and
ingress on the destination pod. The included policies make the
control-plane and observability paths (DNS, istiod, and Prometheus
scraping) explicit, since a strict default-deny baseline would otherwise
break sidecar injection and metrics collection.

## Uninstall

```powershell
.\uninstall-secstack.ps1
```

Cilium is intentionally left in place, as removing the CNI from a running
cluster is disruptive.
