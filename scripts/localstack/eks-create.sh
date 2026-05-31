#!/usr/bin/env bash
set -euo pipefail

AWS_REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-1}}"
AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-$AWS_REGION}"
AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID:-test}"
AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY:-test}"
AWS_ENDPOINT_URL="${AWS_ENDPOINT_URL:-http://localhost:4566}"
CLUSTER_NAME="${LOCALSTACK_EKS_CLUSTER_NAME:-enterprise-devops-local-eks}"
NODEGROUP_NAME="${LOCALSTACK_EKS_NODEGROUP_NAME:-enterprise-devops-local-ng}"
ROLE_ARN="${LOCALSTACK_EKS_ROLE_ARN:-arn:aws:iam::000000000000:role/localstack-eks-role}"
NODE_ROLE_ARN="${LOCALSTACK_EKS_NODE_ROLE_ARN:-arn:aws:iam::000000000000:role/localstack-eks-node-role}"
VPC_NAME="${CLUSTER_NAME}-vpc"
SUBNET_A_NAME="${CLUSTER_NAME}-subnet-a"
SUBNET_B_NAME="${CLUSTER_NAME}-subnet-b"

export AWS_REGION AWS_DEFAULT_REGION AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY

AWS_CMD=(aws --endpoint-url="$AWS_ENDPOINT_URL")
CURL_CMD=(curl -fsS)
if [[ "$AWS_ENDPOINT_URL" == https://* ]]; then
  AWS_CMD+=(--no-verify-ssl)
  CURL_CMD=(curl -k -fsS)
fi

wait_for_localstack() {
  echo "Waiting for LocalStack at ${AWS_ENDPOINT_URL}..."
  for _ in $(seq 1 90); do
    if "${CURL_CMD[@]}" "${AWS_ENDPOINT_URL}/_localstack/health" >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  echo "LocalStack is not reachable at ${AWS_ENDPOINT_URL}" >&2
  exit 1
}

aws_call() {
  local output
  if ! output=$("${AWS_CMD[@]}" "$@" 2>&1); then
    echo "$output" >&2
    if grep -Eqi "not included within your LocalStack license|available in an upgraded license|not yet implemented or pro feature" <<<"$output"; then
      cat >&2 <<'EOF'
LocalStack EKS is not available in the currently running LocalStack instance or license.

Options:
  1. Use a LocalStack license that includes EKS, then rerun:
     LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-eks-create

  2. For normal local Kubernetes validation, use minikube or kind:
     make minikube-create minikube-load-image helm-localstack-install KUBE_LOCAL_PROVIDER=minikube
EOF
    fi
    exit 1
  fi
  printf '%s\n' "$output"
}

aws_try() {
  "${AWS_CMD[@]}" "$@" >/dev/null 2>&1
}

wait_for_localstack

echo "Checking LocalStack identity..."
aws_call sts get-caller-identity --region "$AWS_REGION" >/dev/null

echo "Ensuring LocalStack EKS network..."
VPC_ID="$(aws_call ec2 describe-vpcs \
  --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=${VPC_NAME}" \
  --query 'Vpcs[0].VpcId' \
  --output text)"
if [ "$VPC_ID" = "None" ] || [ -z "$VPC_ID" ]; then
  VPC_ID="$(aws_call ec2 create-vpc \
    --region "$AWS_REGION" \
    --cidr-block 10.42.0.0/16 \
    --query 'Vpc.VpcId' \
    --output text)"
  aws_call ec2 create-tags --region "$AWS_REGION" --resources "$VPC_ID" --tags "Key=Name,Value=${VPC_NAME}" >/dev/null
fi

SUBNET_A_ID="$(aws_call ec2 describe-subnets \
  --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=${SUBNET_A_NAME}" \
  --query 'Subnets[0].SubnetId' \
  --output text)"
if [ "$SUBNET_A_ID" = "None" ] || [ -z "$SUBNET_A_ID" ]; then
  SUBNET_A_ID="$(aws_call ec2 create-subnet \
    --region "$AWS_REGION" \
    --vpc-id "$VPC_ID" \
    --cidr-block 10.42.1.0/24 \
    --availability-zone "${AWS_REGION}a" \
    --query 'Subnet.SubnetId' \
    --output text)"
  aws_call ec2 create-tags --region "$AWS_REGION" --resources "$SUBNET_A_ID" --tags "Key=Name,Value=${SUBNET_A_NAME}" >/dev/null
fi

SUBNET_B_ID="$(aws_call ec2 describe-subnets \
  --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=${SUBNET_B_NAME}" \
  --query 'Subnets[0].SubnetId' \
  --output text)"
if [ "$SUBNET_B_ID" = "None" ] || [ -z "$SUBNET_B_ID" ]; then
  SUBNET_B_ID="$(aws_call ec2 create-subnet \
    --region "$AWS_REGION" \
    --vpc-id "$VPC_ID" \
    --cidr-block 10.42.2.0/24 \
    --availability-zone "${AWS_REGION}b" \
    --query 'Subnet.SubnetId' \
    --output text)"
  aws_call ec2 create-tags --region "$AWS_REGION" --resources "$SUBNET_B_ID" --tags "Key=Name,Value=${SUBNET_B_NAME}" >/dev/null
fi

if aws_try eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION"; then
  echo "EKS cluster already exists: ${CLUSTER_NAME}"
else
  echo "Creating LocalStack EKS cluster: ${CLUSTER_NAME}"
  aws_call eks create-cluster \
    --region "$AWS_REGION" \
    --name "$CLUSTER_NAME" \
    --role-arn "$ROLE_ARN" \
    --resources-vpc-config "subnetIds=${SUBNET_A_ID},${SUBNET_B_ID}" \
    --tags '{"_lb_ports_":"8081"}' >/dev/null
fi

echo "Waiting for EKS cluster to become ACTIVE..."
aws_call eks wait cluster-active --region "$AWS_REGION" --name "$CLUSTER_NAME" >/dev/null

echo "Creating kubeconfig context..."
aws_call eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME" >/dev/null
kubectl config use-context "arn:aws:eks:${AWS_REGION}:000000000000:cluster/${CLUSTER_NAME}" >/dev/null

if aws_try eks describe-nodegroup --region "$AWS_REGION" --cluster-name "$CLUSTER_NAME" --nodegroup-name "$NODEGROUP_NAME"; then
  echo "EKS node group already exists: ${NODEGROUP_NAME}"
else
  echo "Creating LocalStack EKS node group: ${NODEGROUP_NAME}"
  aws_call eks create-nodegroup \
    --region "$AWS_REGION" \
    --cluster-name "$CLUSTER_NAME" \
    --nodegroup-name "$NODEGROUP_NAME" \
    --node-role "$NODE_ROLE_ARN" \
    --subnets "$SUBNET_A_ID" "$SUBNET_B_ID" \
    --scaling-config minSize=1,maxSize=1,desiredSize=1 >/dev/null
  aws_call eks wait nodegroup-active --region "$AWS_REGION" --cluster-name "$CLUSTER_NAME" --nodegroup-name "$NODEGROUP_NAME" >/dev/null
fi

echo "LocalStack EKS cluster is ready."
kubectl get nodes
