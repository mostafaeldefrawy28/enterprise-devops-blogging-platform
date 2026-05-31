#!/usr/bin/env bash
set -euo pipefail

APP_NAME="${APP_NAME:-enterprise-devops-blogging-platform}"
NAMESPACE="${KUBE_LOCAL_NAMESPACE:-enterprise-devops-blogging-local}"
LOCAL_PORT="${LOCAL_PORT:-8080}"

kubectl rollout status deployment/"$APP_NAME" -n "$NAMESPACE" --timeout=180s

kubectl port-forward -n "$NAMESPACE" "svc/${APP_NAME}" "${LOCAL_PORT}:80" >/tmp/enterprise-devops-blogging-platform-port-forward.log 2>&1 &
PORT_FORWARD_PID=$!

cleanup() {
  kill "$PORT_FORWARD_PID" >/dev/null 2>&1 || true
}
trap cleanup EXIT

sleep 5
curl -fsS "http://localhost:${LOCAL_PORT}/actuator/health"
echo
