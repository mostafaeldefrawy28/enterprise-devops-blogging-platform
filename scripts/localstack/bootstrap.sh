#!/usr/bin/env bash
set -euo pipefail

AWS_REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-1}}"
AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-$AWS_REGION}"
AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID:-test}"
AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY:-test}"
AWS_ENDPOINT_URL="${AWS_ENDPOINT_URL:-http://localhost:4566}"
ECR_REPOSITORY="${ECR_REPOSITORY:-enterprise-devops-blogging-platform}"
LOCALSTACK_ACCOUNT_ID="${LOCALSTACK_ACCOUNT_ID:-000000000000}"
LOCALSTACK_CREATE_ECR="${LOCALSTACK_CREATE_ECR:-false}"

export AWS_REGION AWS_DEFAULT_REGION AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY

if command -v awslocal >/dev/null 2>&1; then
  AWS_CMD=(awslocal)
else
  AWS_CMD=(aws --endpoint-url="$AWS_ENDPOINT_URL")
fi

CURL_CMD=(curl -fsS)
if [[ "$AWS_ENDPOINT_URL" == https://* ]]; then
  CURL_CMD=(curl -k -fsS)
  if ! command -v awslocal >/dev/null 2>&1; then
    AWS_CMD+=(--no-verify-ssl)
  fi
fi

echo "Waiting for LocalStack at ${AWS_ENDPOINT_URL}..."
for _ in $(seq 1 60); do
  if "${CURL_CMD[@]}" "${AWS_ENDPOINT_URL}/_localstack/health" >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

if ! "${CURL_CMD[@]}" "${AWS_ENDPOINT_URL}/_localstack/health" >/dev/null 2>&1; then
  echo "LocalStack is not reachable at ${AWS_ENDPOINT_URL}" >&2
  exit 1
fi

echo "Checking LocalStack STS identity..."
"${AWS_CMD[@]}" sts get-caller-identity --region "$AWS_REGION" >/dev/null

if [ "$LOCALSTACK_CREATE_ECR" = "true" ]; then
  echo "Ensuring LocalStack ECR repository exists: ${ECR_REPOSITORY}"
  if "${AWS_CMD[@]}" ecr describe-repositories \
    --region "$AWS_REGION" \
    --repository-names "$ECR_REPOSITORY" >/dev/null 2>&1; then
    echo "ECR repository already exists: ${ECR_REPOSITORY}"
  else
    if ! create_output=$("${AWS_CMD[@]}" ecr create-repository \
      --region "$AWS_REGION" \
      --repository-name "$ECR_REPOSITORY" 2>&1); then
      echo "$create_output" >&2
      if grep -Eqi "not yet implemented or pro feature|not included within your LocalStack license|available in an upgraded license" <<<"$create_output"; then
        cat >&2 <<'EOF'
LocalStack ECR is not available in the currently running LocalStack instance or license.

Options:
  1. Upgrade/enable a LocalStack license that includes ECR, then rerun:
     LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-push

  2. Skip LocalStack ECR and use a plain local registry:
     make local-registry-push

  3. For local Kubernetes only, load the image directly:
     make minikube-load-image
     # or
     make kind-load-image
EOF
      fi
      exit 1
    fi
    echo "Created ECR repository: ${ECR_REPOSITORY}"
  fi

  echo "Registry: ${LOCALSTACK_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.localhost.localstack.cloud:4566"
  echo "Image repository: ${LOCALSTACK_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.localhost.localstack.cloud:4566/${ECR_REPOSITORY}"
else
  echo "Skipping ECR creation. Set LOCALSTACK_CREATE_ECR=true only when your LocalStack license includes ECR."
fi

echo "LocalStack bootstrap complete."
