#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="${LOCALSTACK_EKS_CLUSTER_NAME:-enterprise-devops-local-eks}"
AWS_REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-1}}"
NAMESPACE="${KUBE_LOCAL_NAMESPACE:-enterprise-devops-blogging-local}"
CHART_PATH="${CHART_PATH:-kubernetes/helm/enterprise-devops-blogging-platform}"
VALUES_FILE="${HELM_VALUES_FILE:-${CHART_PATH}/values-localstack.yaml}"
IMAGE_REPOSITORY="${IMAGE_REPOSITORY:-enterprise-devops-blogging-platform}"
IMAGE_TAG="${IMAGE_TAG:-local}"
DB_SECRET_NAME="${DB_SECRET_NAME:-enterprise-devops-blogging-platform-db}"
DB_PASSWORD="${DB_PASSWORD:-change_me}"
DB_HOST="${KUBE_LOCAL_DB_HOST:-host.docker.internal}"
CONTEXT_NAME="arn:aws:eks:${AWS_REGION}:000000000000:cluster/${CLUSTER_NAME}"

if ! kubectl config get-contexts "$CONTEXT_NAME" >/dev/null 2>&1; then
  cat >&2 <<EOF
LocalStack EKS kubeconfig context does not exist: ${CONTEXT_NAME}

The LocalStack EKS cluster was not created. In your current setup, LocalStack reported that EKS is not included in the license.

Use one of these instead:
  make minikube-create minikube-load-image helm-localstack-install KUBE_LOCAL_PROVIDER=minikube
  make kind-create kind-load-image helm-localstack-install KUBE_LOCAL_PROVIDER=kind
EOF
  exit 1
fi

if [ "$IMAGE_REPOSITORY" = "enterprise-devops-blogging-platform" ]; then
  cat >&2 <<'EOF'
Warning: LocalStack EKS nodes may not be able to pull a host-local Docker image by name.
For reliable app deployment on LocalStack EKS, set IMAGE_REPOSITORY to a registry reachable from the embedded k3s/k3d cluster.
If your LocalStack license includes ECR, use the LocalStack ECR repository. Otherwise, minikube/kind direct image loading is simpler.
EOF
fi

kubectl config use-context "$CONTEXT_NAME" >/dev/null
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic "$DB_SECRET_NAME" \
  --namespace "$NAMESPACE" \
  --from-literal=DB_PASSWORD="$DB_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install enterprise-devops-blogging-platform "$CHART_PATH" \
  --namespace "$NAMESPACE" \
  --create-namespace \
  -f "$VALUES_FILE" \
  --set image.repository="$IMAGE_REPOSITORY" \
  --set image.tag="$IMAGE_TAG" \
  --set database.host="$DB_HOST"

kubectl rollout status deployment/enterprise-devops-blogging-platform -n "$NAMESPACE" --timeout=180s
kubectl get pods,svc,ingress -n "$NAMESPACE"
