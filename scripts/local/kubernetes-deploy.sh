#!/usr/bin/env bash
set -euo pipefail

APP_NAME="${APP_NAME:-enterprise-devops-blogging-platform}"
NAMESPACE="${KUBE_LOCAL_NAMESPACE:-enterprise-devops-blogging-local}"
CHART_PATH="${HELM_CHART_PATH:-kubernetes/helm/enterprise-devops-blogging-platform}"
VALUES_FILE="${HELM_VALUES_FILE:-${CHART_PATH}/values-localstack.yaml}"
IMAGE_REPOSITORY="${IMAGE_REPOSITORY:-$APP_NAME}"
IMAGE_TAG="${IMAGE_TAG:-local}"
DB_PASSWORD="${DB_PASSWORD:-change_me}"
KUBE_LOCAL_PROVIDER="${KUBE_LOCAL_PROVIDER:-minikube}"

if [ -z "${KUBE_LOCAL_DB_HOST:-}" ]; then
  case "$KUBE_LOCAL_PROVIDER" in
    minikube)
      KUBE_LOCAL_DB_HOST="$(minikube ssh -- "getent hosts host.minikube.internal" 2>/dev/null | awk '{print $1}' | head -n1 || true)"
      KUBE_LOCAL_DB_HOST="${KUBE_LOCAL_DB_HOST:-host.minikube.internal}"
      ;;
    kind)
      KUBE_LOCAL_DB_HOST="host.docker.internal"
      ;;
    *)
      KUBE_LOCAL_DB_HOST="host.docker.internal"
      ;;
  esac
fi

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

kubectl create secret generic "${APP_NAME}-db" \
  --namespace "$NAMESPACE" \
  --from-literal=DB_PASSWORD="$DB_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install "$APP_NAME" "$CHART_PATH" \
  --namespace "$NAMESPACE" \
  --create-namespace \
  -f "$VALUES_FILE" \
  --set image.repository="$IMAGE_REPOSITORY" \
  --set image.tag="$IMAGE_TAG" \
  --set database.host="$KUBE_LOCAL_DB_HOST"

kubectl rollout status deployment/"$APP_NAME" -n "$NAMESPACE" --timeout=180s

echo "Local Kubernetes deployment is ready in namespace ${NAMESPACE}."
