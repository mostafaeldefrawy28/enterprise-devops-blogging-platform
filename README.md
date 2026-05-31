# Enterprise DevOps Blogging Platform

<div align="center">
  <h1>EDBP</h1>
  <h2>Enterprise DevOps Blogging Platform</h2>
  <p>Spring Boot blogging application packaged for Docker, PostgreSQL, Helm, Argo CD, Jenkins, SonarQube, Trivy, and standalone Kubernetes.</p>
</div>

![Enterprise DevOps Blogging Platform](Images/blogapp.gif)

## Author

Author: Mostafa Mansor ElDefrawy

Owner: Mostafa Mansor ElDefrawy

## Project Overview

Enterprise DevOps Blogging Platform is a Spring Boot 3.5.14 blogging application with Thymeleaf, Spring Security, Spring Data JPA, Actuator health endpoints, Docker packaging, Docker Compose local development, Jenkins CI/CD, Helm deployment, and optional Argo CD GitOps.

Kubernetes is cloud-neutral and lives under `kubernetes/`. The app is stateless. PostgreSQL is external for production and H2 is kept only for tests.

## Tech Stack

- Java 17
- Spring Boot 3.5.14
- Maven Wrapper
- Thymeleaf
- Spring Security
- Spring Data JPA
- PostgreSQL runtime database
- H2 test database
- Spring Boot Actuator
- Docker and Docker Compose
- LocalStack for local AWS service emulation
- Generic container registry
- Standalone Kubernetes
- Helm
- Argo CD
- Jenkins
- SonarQube
- Trivy

## Project Details

- Maven groupId: `com.mostafa.blogging`
- Maven artifactId: `enterprise-devops-blogging-platform`
- Spring application name: `enterprise-devops-blogging-platform`
- Java package: `com.example.twitterapp`
- Main class: `EnterpriseDevOpsBloggingPlatformApplication`
- Runtime configuration: `src/main/resources/application.yml`
- Test profile: `src/test/resources/application-test.yml`
- Docker image name: `enterprise-devops-blogging-platform`
- Active Kubernetes folder: `kubernetes/`
- Helm chart: `kubernetes/helm/enterprise-devops-blogging-platform`
- Argo CD manifests: `kubernetes/argocd/`
- Default local URL: `http://localhost:8080`
- Health URL: `http://localhost:8080/actuator/health`

## Screenshots

**Login Page**

![Login Page](Images/Blogging%20apps.png)

**Home Page**

![Home Page](Images/homepage.png)

**Post Page**

![Post Page](Images/post.png)

## Configuration

Application runtime variables:

```bash
SPRING_PROFILES_ACTIVE=local
SERVER_PORT=8080
DB_HOST=localhost
DB_PORT=5432
DB_NAME=blogging_app
DB_USERNAME=blogging_app
DB_PASSWORD=change_me
JPA_DDL_AUTO=update
```

Deployment variables:

```bash
REGISTRY_URL=registry.example.com
REGISTRY_USERNAME=
REGISTRY_PASSWORD=
IMAGE_REPOSITORY=registry.example.com/enterprise-devops-blogging-platform
IMAGE_TAG=latest
KUBE_CONTEXT=
TARGET_NAMESPACE=enterprise-devops-blogging-prod
POSTGRES_HOST=postgres.example.com
POSTGRES_PORT=5432
POSTGRES_DB=blogging_app
POSTGRES_USER=blogging_app
POSTGRES_PASSWORD=replace-me
```

No real passwords should be committed. Copy `.env.example` to `.env` for local Docker Compose values.

For local AWS emulation, copy `.env.localstack.example` to `.env.localstack` only if you want to customize the safe defaults.

## Local Run With Maven

Start PostgreSQL first, then run:

```bash
export SPRING_PROFILES_ACTIVE=local
export DB_HOST=localhost
export DB_PORT=5432
export DB_NAME=blogging_app
export DB_USERNAME=blogging_app
export DB_PASSWORD=change_me
./mvnw spring-boot:run
```

Open:

```text
http://localhost:8080
```

## Run Tests

```bash
./mvnw clean test
```

Tests use the `test` profile and an in-memory H2 database.

## Build Package

```bash
./mvnw clean package
```

## Local Run With Docker Compose

```bash
cp .env.example .env
docker compose up -d --build
curl -f http://localhost:8080/actuator/health
docker compose logs app
docker compose down -v
```

Docker Compose starts PostgreSQL 16 plus the Spring Boot app on port `8080`.

## Local AWS Emulation With LocalStack

LocalStack is used for local DevOps validation without touching a real AWS account. The Spring Boot app currently does not call AWS services directly, so the default LocalStack bootstrap validates local AWS connectivity with STS only.

This project runs LocalStack with Docker Compose, so do not install it with system `pip`. If Ubuntu/Debian shows `externally-managed-environment`, use the Docker Compose commands below. Optional CLI installs should use `pipx` or a Python virtual environment.

If you have a LocalStack Pro token, use the Pro image and pass the token at runtime without saving it in Git:

```bash
LOCALSTACK_IMAGE=localstack/localstack-pro \
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' \
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d --force-recreate localstack
curl -k -fsS https://localhost.localstack.cloud:4566/_localstack/info
```

Shortcut:

```bash
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-pro-up
```

Use `http://localstack:4566` inside containers. Use `http://localhost:4566` from the host by default, or `https://localhost.localstack.cloud:4566` when you specifically want the LocalStack domain endpoint.

Start PostgreSQL plus LocalStack:

```bash
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d localstack postgres
curl -fsS http://localhost:4566/_localstack/health
```

Bootstrap local AWS-like resources:

```bash
scripts/localstack/bootstrap.sh
```

Run the full local app stack with the `localstack` Spring profile:

```bash
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d --build
curl -f http://localhost:8080/actuator/health
docker compose -f docker-compose.yml -f docker-compose.localstack.yml down -v
```

LocalStack ECR requires a license that includes ECR. If your license does not include it, use the local Docker registry instead:

```bash
make local-registry-push
```

That publishes:

```text
localhost:5000/enterprise-devops-blogging-platform:local
```

If your LocalStack license includes ECR, you can optionally create an emulated ECR repository and push the image:

```bash
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-push
```

LocalStack ECR image repository:

```text
000000000000.dkr.ecr.us-east-1.localhost.localstack.cloud:4566/enterprise-devops-blogging-platform
```

## Docker Image

Build locally:

```bash
docker build -t enterprise-devops-blogging-platform:local .
```

Tag and push to any registry:

```bash
docker tag enterprise-devops-blogging-platform:local REGISTRY_URL/enterprise-devops-blogging-platform:latest
docker login REGISTRY_URL
docker push REGISTRY_URL/enterprise-devops-blogging-platform:latest
```

## Standalone Kubernetes With Helm

Kubernetes deployment assets are in `kubernetes/`. Helm is the active deployment path. Do not deploy another Kubernetes path in parallel.

Check the current cluster:

```bash
kubectl config current-context
```

Create namespace and database secret:

```bash
kubectl create namespace enterprise-devops-blogging-prod

kubectl create secret generic enterprise-devops-blogging-platform-db \
  --namespace enterprise-devops-blogging-prod \
  --from-literal=DB_PASSWORD='replace-me'
```

Validate:

```bash
helm lint kubernetes/helm/enterprise-devops-blogging-platform

helm template enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-prod.yaml \
  --namespace enterprise-devops-blogging-prod
```

Validate local LocalStack values:

```bash
helm lint kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml

helm template enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml \
  --namespace enterprise-devops-blogging-local
```

Deploy to local Kubernetes with minikube:

```bash
make localstack-up
make minikube-create
make minikube-load-image
make helm-localstack-install KUBE_LOCAL_PROVIDER=minikube
make helm-localstack-health
```

Deploy to local Kubernetes with kind:

```bash
make localstack-up
make kind-create
make kind-load-image
make helm-localstack-install KUBE_LOCAL_PROVIDER=kind
make helm-localstack-health
```

Optional LocalStack EKS, only when your LocalStack license includes EKS:

```bash
LOCALSTACK_AUTH_TOKEN='YOUR_LOCALSTACK_TOKEN' make localstack-eks-up
make localstack-eks-create
make localstack-eks-deploy
kubectl get nodes
kubectl get pods -n enterprise-devops-blogging-local
```

If EKS is not included in your LocalStack license, use minikube or kind above.

Deploy:

```bash
helm upgrade --install enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  --namespace enterprise-devops-blogging-prod \
  --create-namespace \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-prod.yaml \
  --set image.repository=REGISTRY_URL/enterprise-devops-blogging-platform \
  --set image.tag=latest
```

Inspect:

```bash
kubectl get pods -n enterprise-devops-blogging-prod
kubectl get svc -n enterprise-devops-blogging-prod
kubectl get ingress -n enterprise-devops-blogging-prod
kubectl logs -n enterprise-devops-blogging-prod deployment/enterprise-devops-blogging-platform
```

Ingress is generic and defaults to class `nginx`. You can use NGINX Ingress, Traefik, HAProxy, or another ingress controller by changing Helm values.

## Optional Argo CD GitOps

Argo CD can sync the Helm chart from Git into any Kubernetes cluster.

Replace placeholders in `kubernetes/argocd/application.yaml`:

- `YOUR_GITHUB_REPO_URL`
- `YOUR_TARGET_NAMESPACE`
- `GITOPS_TARGET_REVISION`
- `HELM_VALUES_FILE`
- `IMAGE_REPOSITORY`
- `IMAGE_TAG`

Apply:

```bash
kubectl create namespace argocd
kubectl apply -f kubernetes/argocd/projects/enterprise-devops-project.yaml
kubectl apply -f kubernetes/argocd/application.yaml
```

For multi-environment GitOps:

```bash
kubectl apply -f kubernetes/argocd/app-of-apps.yaml
```

Use either the single Application or App-of-Apps for a given environment.

## Jenkins CI/CD

Jenkins remains the main CI/CD tool. The pipeline performs:

- Checkout
- Environment validation
- Maven compile
- Maven tests
- SonarQube analysis and quality gate
- Trivy filesystem scan
- Maven package
- Docker build
- Trivy image scan
- Generic registry login and push
- Helm lint and template validation
- Optional Argo CD registration and sync
- Optional smoke test against `/actuator/health`
- Optional rollback using Argo CD history

Required Jenkins agent tools/plugins:

- Jenkins JDK tool named `jdk17`; the pipeline sets `JAVA_HOME` and prepends `${JAVA_HOME}/bin` to `PATH` so Maven runs with Java 17 even if the agent default Java is newer
- Docker CLI
- kubectl configured with a working context
- Helm
- Trivy
- SonarQube server config named `sonar`
- Sonar token credential ID `sonar-token`
- Optional: AnsiColor plugin if you want colored logs, but the Jenkinsfile does not require it
- Email Extension plugin if email notifications are used
- Slack plugin if Slack notifications are used

Default Jenkins environment values are already set for the GitLab project in the `Jenkinsfile`. Override them from the Jenkins job only when needed:

```bash
REGISTRY_URL=registry.gitlab.com
GITOPS_REPO_URL=https://gitlab.com/defo14/fullstack-blogging-app.git
TARGET_NAMESPACE=fullstack-blogging-app
IMAGE_REPOSITORY=registry.gitlab.com/defo14/fullstack-blogging-app/enterprise-devops-blogging-platform
```

Optional Jenkins environment variables:

```bash
REGISTRY_CREDENTIALS_ID=registry-credentials
REGISTRY_USERNAME=registry-user
REGISTRY_PASSWORD=registry-password
IMAGE_TAG=latest
KUBE_CONTEXT=your-kubernetes-context
HELM_VALUES_FILE=kubernetes/helm/enterprise-devops-blogging-platform/values-prod.yaml
GITOPS_TARGET_REVISION=main
ARGOCD_SERVER=argocd.example.com
ARGOCD_AUTH_TOKEN=argocd-token
SMOKE_TEST_URL=http://your-ingress-host
EMAIL_RECIPIENTS=mostafa.mansor.eldefrawy@example.com
SLACK_CHANNEL=#deployments
USE_LOCALSTACK=false
AWS_REGION=us-east-1
AWS_ENDPOINT_URL=http://localhost:4566
RUN_LOCALSTACK_COMPOSE_TEST=true
RUN_LOCAL_K8S_VALIDATION=false
RUN_ARGOCD_LOCALSTACK=false
```

When `USE_LOCALSTACK=true`, Jenkins uses LocalStack endpoints and `values-localstack.yaml`, skips Argo CD by default, and does not push to any registry unless `LOCALSTACK_PUSH_IMAGE=true`.
By default, Jenkins local mode builds and validates the image locally without pushing it. Set `LOCALSTACK_PUSH_IMAGE=true` only when your LocalStack license includes ECR.

## Architecture Documentation

See:

```text
docs/standalone-kubernetes-architecture.md
docs/localstack.md
kubernetes/README.md
```

## Validation Commands

```bash
git status
./mvnw -version
./mvnw clean test
./mvnw clean package
docker build -t enterprise-devops-blogging-platform:local .
docker compose config
docker compose up -d --build
curl -f http://localhost:8080/actuator/health
docker compose logs app
docker compose down -v
docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d
scripts/localstack/bootstrap.sh
helm lint kubernetes/helm/enterprise-devops-blogging-platform
helm lint kubernetes/helm/enterprise-devops-blogging-platform -f kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml
helm template enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform -f kubernetes/helm/enterprise-devops-blogging-platform/values-prod.yaml
kubectl apply --dry-run=client -f kubernetes/argocd/application.yaml
```

The Argo CD dry-run command requires the Argo CD `Application` CRD to be installed in the current cluster.

## Troubleshooting

- If Maven cannot find Java, install Java 17 and set `JAVA_HOME`.
- If the app fails locally with database errors, confirm PostgreSQL is running and the `DB_*` values match.
- If Docker Compose starts PostgreSQL but the app cannot connect, check `docker compose logs postgres` and `docker compose logs app`.
- If Kubernetes probes fail, check `/actuator/health`, `/actuator/health/liveness`, and `/actuator/health/readiness`.
- If image pull fails in Kubernetes, check `image.repository`, `image.tag`, and registry credentials.
- If Argo CD is not syncing, verify the repo URL, chart path, namespace, and image values.
- If ingress does not work, verify the installed ingress controller and `ingress.className`.
- If LocalStack bootstrap fails, confirm `http://localhost:4566/_localstack/health` is reachable and the AWS CLI or `awslocal` is installed.
