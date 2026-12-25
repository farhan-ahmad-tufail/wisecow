#!/usr/bin/env bash
# Deploy Wisecow to the current kubectl context. Usage: scripts/deploy.sh <image>
set -euo pipefail

IMAGE="${1:?usage: $0 <image>}"
CERT_MANAGER_VERSION="v1.21.4"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

kubectl apply -f "https://github.com/cert-manager/cert-manager/releases/download/${CERT_MANAGER_VERSION}/cert-manager.yaml"
kubectl -n cert-manager wait --for=condition=Available deployment --all --timeout=180s

kubectl apply -f "$ROOT/k8s/namespace.yaml"
# The webhook can take a few seconds to accept requests after it is Available
for attempt in {1..12}; do
  kubectl apply -f "$ROOT/k8s/tls.yaml" && break
  [[ $attempt -eq 12 ]] && exit 1
  sleep 5
done

kubectl apply -f "$ROOT/k8s/service.yaml" -f "$ROOT/k8s/ingress.yaml"
sed "s#wisecow:local#${IMAGE}#" "$ROOT/k8s/deployment.yaml" | kubectl apply -f -

kubectl -n wisecow wait --for=condition=Ready certificate/wisecow-tls --timeout=120s
kubectl -n wisecow rollout status deployment/wisecow --timeout=180s
