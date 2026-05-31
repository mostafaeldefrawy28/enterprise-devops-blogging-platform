# LocalStack Local AWS Workflow

This project does not use AWS SDK clients inside the Spring Boot application. LocalStack is used for local DevOps validation without touching a real AWS account. The default bootstrap validates AWS-like connectivity with STS only.

Kubernetes is not replaced by LocalStack. Use Docker Compose for local app development, and use minikube or kind when you want to validate the Helm chart on a local Kubernetes cluster.

## Prerequisites

- Docker and Docker Compose.
- AWS CLI, or `awslocal` from `awscli-local`.
- `curl`.
- Helm 3.
- Optional: minikube or kind plus kubectl for local Kubernetes validation.

You do not need to install the `localstack` Python package for this project. LocalStack runs as a Docker container from `docker-compose.localstack.yml`, which avoids Python system package issues such as PEP 668 `externally-managed-environment`.

If you specifically want the optional LocalStack CLI, install it outside the system Python:

```bash
python3 -m venv .venv-localstack
. .venv-localstack/bin/activate
pip install localstack awscli-local
```

Or use `pipx`:

```bash
pipx install localstack
pipx install awscli-local
```

Do not commit `LOCALSTACK_AUTH_TOKEN` or any real token. If a token was pasted into a shell or shared, rotate it from your LocalStack account.

## Optional LocalStack Pro Token

If you have a LocalStack Pro token, use the Pro image and pass the token from the shell when starting the container. Do not write the real token into `.env`, `.env.localstack`, README files, or Git history.

```bash
LOCALSTACK_IMAGE=localstack/localstack-pro \
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' \
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d --force-recreate localstack
```

Or use the Make target:

```bash
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-pro-up
```

From the host, you can check license activation on the LocalStack domain endpoint:

```bash
curl -k -fsS https://localhost.localstack.cloud:4566/_localstack/info
```

The Pro response should include `"edition": "pro"` and `"is_license_activated": true`.

If you see `Could not connect to a licensed LocalStack instance`, check the running image first:

```bash
docker ps --filter name=enterprise-devops-localstack --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
```

If it shows `localstack/localstack:3.8.1` or another non-Pro/old image, recreate it with the Pro command above. If needed, clean the old container and volume:

```bash
docker compose -f docker-compose.yml -f docker-compose.localstack.yml down -v
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-pro-up
```

If `curl -k https://localhost.localstack.cloud:4566/_localstack/info` returns `curl: (35) Send failure: Broken pipe`, wait a few seconds and retry. You can also use the plain host endpoint, which is enough for this project:

```bash
curl -fsS http://localhost:4566/_localstack/info
```

If Docker keeps showing `health: starting`, inspect the health check output:

```bash
docker inspect --format '{{json .State.Health}}' enterprise-devops-localstack
```

Inside Docker containers, keep using:

```text
http://localstack:4566
```

From the host, this project defaults to:

```text
http://localhost:4566
```

If you prefer the LocalStack domain endpoint for host-side AWS CLI calls, set:

```bash
AWS_ENDPOINT_URL=https://localhost.localstack.cloud:4566 scripts/localstack/bootstrap.sh
```

## Start LocalStack

```bash
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d localstack postgres
curl -fsS http://localhost:4566/_localstack/health
```

The Compose overlay uses safe local credentials:

```text
AWS_ACCESS_KEY_ID=test
AWS_SECRET_ACCESS_KEY=test
AWS_REGION=us-east-1
AWS_ENDPOINT_URL=http://localhost:4566
```

## Bootstrap Local AWS Resources

The bootstrap script is idempotent. Because the application currently has no direct AWS SDK dependency, the default bootstrap does not create application resources. It validates LocalStack health and STS identity.

```bash
scripts/localstack/bootstrap.sh
```

LocalStack ECR requires the Pro image and a license that includes ECR. Enable the optional repository creation with a token from the shell only if your license includes ECR:

```bash
LOCALSTACK_IMAGE=localstack/localstack-pro \
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' \
LOCALSTACK_SERVICES=sts,ecr \
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d --force-recreate localstack

LOCALSTACK_CREATE_ECR=true scripts/localstack/bootstrap.sh
```

Run it multiple times safely.

## Run the App With Docker Compose and LocalStack

```bash
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d --build
curl -f http://localhost:8080/actuator/health
docker compose -f docker-compose.yml -f docker-compose.localstack.yml logs app
docker compose -f docker-compose.yml -f docker-compose.localstack.yml down -v
```

This starts PostgreSQL, LocalStack, and the Spring Boot app with `SPRING_PROFILES_ACTIVE=localstack`.

## Local Image Registry Options

LocalStack ECR is optional and depends on your LocalStack license. If your license does not include ECR, do not use it for local validation. Use a plain local Docker registry or load the image directly into minikube/kind.

Recommended local registry flow:

```bash
make local-registry-push
```

This starts a Docker registry on `localhost:5000`, builds the app image, tags it as:

```text
localhost:5000/enterprise-devops-blogging-platform:local
```

and pushes it to the local registry.

For local Kubernetes without any registry, use direct image loading:

```bash
make minikube-load-image
# or
make kind-load-image
```

## Optional Image Push to LocalStack ECR

Use this only when your LocalStack license includes ECR.

```bash
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-push
```

Equivalent manual commands:

```bash
LOCALSTACK_IMAGE=localstack/localstack-pro \
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' \
LOCALSTACK_SERVICES=sts,ecr \
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d --force-recreate localstack

LOCALSTACK_CREATE_ECR=true scripts/localstack/bootstrap.sh

docker build -t enterprise-devops-blogging-platform:local .

aws --endpoint-url=http://localhost:4566 ecr get-login-password --region us-east-1 \
  | docker login --username AWS --password-stdin 000000000000.dkr.ecr.us-east-1.localhost.localstack.cloud:4566

docker tag enterprise-devops-blogging-platform:local \
  000000000000.dkr.ecr.us-east-1.localhost.localstack.cloud:4566/enterprise-devops-blogging-platform:local

docker push 000000000000.dkr.ecr.us-east-1.localhost.localstack.cloud:4566/enterprise-devops-blogging-platform:local
```

If LocalStack returns `the ecr service is not included within your LocalStack license`, use `make local-registry-push` or `make minikube-load-image` instead.

## Local Kubernetes With Helm

Recommended local Kubernetes flow is still minikube or kind. LocalStack EKS is optional and depends on your LocalStack license.

Use minikube:

```bash
make localstack-up
make minikube-create
make minikube-load-image
make helm-localstack-install KUBE_LOCAL_PROVIDER=minikube
make helm-localstack-health
```

Use kind:

```bash
make localstack-up
make kind-create
make kind-load-image
make helm-localstack-install KUBE_LOCAL_PROVIDER=kind
make helm-localstack-health
```

The local Helm values file is:

```text
kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml
```

For local Kubernetes, the chart uses the image loaded directly into kind or minikube:

```text
enterprise-devops-blogging-platform:local
```

The local PostgreSQL database still comes from Docker Compose. The default database host is `host.minikube.internal` for minikube. For kind, the Makefile uses `host.docker.internal`; on some Linux Docker installations, you may need to provide an equivalent host gateway DNS setup or override:

```bash
make helm-localstack-install KUBE_LOCAL_PROVIDER=kind KUBE_LOCAL_DB_HOST=YOUR_HOST_GATEWAY_NAME
```

## Optional LocalStack EKS

LocalStack EKS uses the EKS API locally and creates an embedded Kubernetes cluster through Docker/k3s. It is useful for testing EKS API workflows, but it is still local Docker-backed Kubernetes, not a real AWS EKS control plane.

Requirements:

- LocalStack image: `localstack/localstack-pro`.
- A LocalStack license that includes EKS.
- Docker socket access from the LocalStack container.
- `kubectl`, `aws`, Docker, and Helm on the host.

Start LocalStack with EKS services:

```bash
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-eks-up
```

Create the local EKS cluster and kubeconfig context:

```bash
make localstack-eks-create
```

Deploy this app with Helm to the LocalStack-created EKS context:

```bash
make localstack-eks-deploy
```

For this app, the Kubernetes nodes must be able to pull the Docker image. The most reliable LocalStack EKS image flow is LocalStack ECR, but that requires a license that includes ECR. If your license does not include ECR, prefer the minikube/kind flow for running this app locally.

Check the cluster:

```bash
kubectl config current-context
kubectl get nodes
kubectl get pods -n enterprise-devops-blogging-local
```

If LocalStack says EKS is not included in your license, use the minikube/kind flow above. If ECR is also not included, keep using `make minikube-load-image`, `make kind-load-image`, or `make local-registry-push`.

## Helm Validation

```bash
helm lint kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml

helm template enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml \
  --namespace enterprise-devops-blogging-local
```

## Jenkins LocalStack Mode

Set:

```bash
USE_LOCALSTACK=true
AWS_REGION=us-east-1
AWS_ENDPOINT_URL=http://localhost:4566
TARGET_NAMESPACE=enterprise-devops-blogging-local
```

In LocalStack mode Jenkins:

- Starts and bootstraps LocalStack without contacting real AWS.
- Builds and validates the Docker image locally.
- Uses `values-localstack.yaml` by default.
- Skips Argo CD registration and sync unless `RUN_ARGOCD_LOCALSTACK=true`.
- Can run Docker Compose integration validation unless `RUN_LOCALSTACK_COMPOSE_TEST=false`.
- Can deploy to kind or minikube when `RUN_LOCAL_K8S_VALIDATION=true`.

Set `LOCALSTACK_PUSH_IMAGE=true` only when your LocalStack license includes ECR. In that case Jenkins pushes to the LocalStack ECR registry instead of a real registry.

Production mode remains unchanged when `USE_LOCALSTACK` is not `true`.

## Cleanup

```bash
docker compose -f docker-compose.yml -f docker-compose.localstack.yml down -v
make helm-localstack-uninstall
```

## Limitations

- LocalStack does not run Kubernetes workloads. Use kind or minikube for Kubernetes.
- The application currently has no AWS SDK integration, so LocalStack endpoint variables are prepared for DevOps tooling and future app clients only.
- EKS infrastructure is archived and optional. LocalStack ECR validation does not create a real EKS cluster.
- LocalStack behavior is close enough for local CI feedback, but production AWS IAM, networking, and managed service behavior must still be validated in the real environment when you intentionally deploy there.
