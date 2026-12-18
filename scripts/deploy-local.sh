#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
kubectl --context=minikube wait --for=condition=Ready node/minikube --timeout=60s
for component in mongodb backend frontend; do
  helm upgrade --install "tasklist-$component" "./charts/$component" \
    --kube-context minikube --namespace tasklist --create-namespace \
    --reset-values --wait --timeout 5m
done
