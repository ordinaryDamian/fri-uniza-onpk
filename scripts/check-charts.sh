#!/usr/bin/env bash
# Lokálne testy bez klastra. Vygenerovaný MongoDB Secret nezapisujeme do logu.
set -euo pipefail
cd "$(dirname "$0")/.."

check_rejected() {
  local chart=$1 error
  shift
  if error=$(helm template "tasklist-$chart" "./charts/$chart" "$@" 2>&1 >/dev/null); then
    echo "Chart $chart prijal neplatný vstup $*" >&2
    exit 1
  fi
  if [[ $error != *schema* && $error != *"appVersion musí"* ]]; then
    echo "Neočakávaná chyba pri kontrole $chart $*" >&2
    exit 1
  fi
}

helm lint ./charts/mongodb ./charts/backend ./charts/frontend
for chart in mongodb backend frontend; do
  helm template "tasklist-$chart" "./charts/$chart" >/dev/null
  helm template "tasklist-$chart" "./charts/$chart" --set environment=aws \
    --set-string resources.requests.cpu=0.125,resources.limits.memory=1Gi >/dev/null
  for setting in environment=bad unknownKey=1 image.tag=latest \
    resources.requests.cpu=invalid resources.limits.cpu=0.0001 \
    resources.requests.memory=invalid resources.limits.memory=-2Mi; do
    check_rejected "$chart" --set-string "$setting"
  done
done
check_rejected frontend --set service.nodePort=29999
check_rejected mongodb --set-string image.tag=8

for chart in frontend backend; do
  check_rejected "$chart" --set replicaCount=0
  check_rejected "$chart" --set-string image.tag=01.0.4
  check_rejected "$chart" --set-string image.tag=1.0.4,appVersion=1.0.3
  deployment=$(helm template "tasklist-$chart" "./charts/$chart" \
    --set-string image.tag=1.0.4 --show-only templates/deployment.yaml)
  grep -Fq "tasklist-$chart:1.0.4" <<<"$deployment"
  grep -A1 'name: APP_VERSION' <<<"$deployment" | grep -Fq 'value: "1.0.4"'
  if [[ $chart == backend ]]; then
    grep -A2 readinessProbe <<<"$deployment" | grep -q 'path: /api/todos'
    grep -A2 livenessProbe <<<"$deployment" | grep -q 'path: /healthz'
  fi
  helm template "tasklist-$chart" "./charts/$chart" \
    --set-string image.tag=1.0.5,appVersion=1.0.5 >/dev/null
done

aws=$(helm template tasklist-frontend ./charts/frontend -f ./charts/frontend/values-aws.yaml)
[[ $aws == *"kind: Ingress"* && $aws == *"type: ClusterIP"* && $aws != *"nodePort:"* ]]
echo "Kontroly chartov prešli."
