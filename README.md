# Enterprise DevOps Blogging Platform

[![CI](https://github.com/mostafaeldefrawy28/enterprise-devops-blogging-platform/actions/workflows/ci.yml/badge.svg)](https://github.com/mostafaeldefrawy28/enterprise-devops-blogging-platform/actions/workflows/ci.yml)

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
REGISTRY_URL=ghcr.io
REGISTRY_USERNAME=
REGISTRY_PASSWORD=
IMAGE_REPOSITORY=ghcr.io/mostafaeldefrawy28/enterprise-devops-blogging-platform
IMAGE_TAG=latest
KUBE_CONTEXT=
TARGET_NAMESPACE=blogging-platform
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

The single Application is configured for this GitHub repository, `main`, the Helm chart with `values-prod.yaml`, and namespace `blogging-platform`. The AppProject authorizes this namespace.

GitHub Actions publishes to `ghcr.io/mostafaeldefrawy28/enterprise-devops-blogging-platform` after successful validation on a push to `main`. Each image receives `sha-<full-commit-sha>` and the moving `latest` tag. Pull requests validate only. The first main run must publish the image before the cluster can pull it.

Before applying, replace the example PostgreSQL hostname and ingress/TLS hosts in `values-prod.yaml` with your database endpoint and **replace with your domain**. Configure the existing database password Secret (`enterprise-devops-blogging-platform-db`, key `DB_PASSWORD`), TLS Secret, and database CIDR for the target cluster. If the GHCR package is private, configure a registry pull Secret and `imagePullSecrets`.

The example Application follows `latest` with `Always` pull policy; a new tag alone does not restart existing pods. For reproducible releases, select a published `sha-<full-commit-sha>` as the Application's `image.tag` parameter (or `image.tag` in values when using Helm directly) and commit that change for Argo CD to reconcile.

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

Use either the single Application or App-of-Apps for a given environment. The optional dev Application expects a `develop` branch; create it or select the intended existing branch before applying App-of-Apps.

## Jenkins CI/CD

GitHub Actions (`.github/workflows/ci.yml`) is the main CI on GitHub, running tests, packaging, a Docker build and Helm lint/template on every push and pull request. Jenkins remains available as a self-hosted alternative. The default pipeline is intentionally simple and avoids production deployment steps unless you explicitly enable them:

- Checkout
- Java 17 validation
- Maven tests
- Maven package
- Optional SonarQube analysis
- Optional Docker build
- Optional Helm lint/template validation
- Optional Trivy filesystem scan

Required Jenkins agent tools/plugins:

- Java 17 installed at `/usr/lib/jvm/java-17-openjdk-amd64`, or override `JAVA17_HOME`.
- Jenkins Credentials Binding support for SonarQube token injection when `RUN_SONAR_ANALYSIS=true`.
- Docker CLI only if `RUN_DOCKER_BUILD` is enabled.
- Helm only if `RUN_HELM_VALIDATE` is enabled.
- Trivy only if `RUN_TRIVY_SCAN` is enabled.

Useful Jenkins parameters:

```bash
RUN_DOCKER_BUILD=false
RUN_HELM_VALIDATE=true
RUN_SONAR_ANALYSIS=false
RUN_TRIVY_SCAN=false
IMAGE_TAG_OVERRIDE=
```

Useful Jenkins environment overrides:

```bash
JAVA17_HOME=/usr/lib/jvm/java-17-openjdk-amd64
IMAGE_REPOSITORY=enterprise-devops-blogging-platform
HELM_VALUES_FILE=kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml
SONAR_HOST_URL=http://localhost:9000
SONAR_TOKEN_CREDENTIAL_ID=sonar-token
```

To enable SonarQube analysis, create a Jenkins `Secret text` credential with ID `sonar-token`, set `SONAR_HOST_URL` to your SonarQube server, then run the job with `RUN_SONAR_ANALYSIS=true`. The Maven build publishes JaCoCo coverage from `target/site/jacoco/jacoco.xml`.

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

## Design decisions & trade-offs

- A Spring Boot application with Thymeleaf and PostgreSQL keeps page rendering, authorization and persistence in one deployable service. This simplifies delivery, while scaling individual features independently would require architectural changes.
- The Java 17 multi-stage Docker build ships a non-root runtime without Maven or a JDK. The images stay focused on runtime needs, while Java upgrades must be coordinated across Maven and both build stages.
- Compose starts PostgreSQL before the app and checks service health, giving contributors a predictable local startup. Local health checks still leave database backup, restore and production resilience to verify.
- Helm packages the Kubernetes deployment and Argo CD is an optional GitOps entry point. Operators can choose their delivery workflow, but registry access, database Secrets and cluster configuration must be supplied for each environment.
- GitHub Actions publishes GHCR images only after successful main-branch validation, and Jenkins remains a self-hosted alternative. This avoids requiring a Jenkins installation for contributors, while maintaining a second pipeline adds upkeep.

## What I would do next

- Demonstrate an immutable GHCR image deployment and rollback in a disposable Kubernetes cluster.
- Validate database backup, restore and migration behavior with realistic test data.
- Establish external secret delivery, TLS and application monitoring for an approved production-like environment.

## Troubleshooting

- If Maven cannot find Java, install Java 17 and set `JAVA_HOME`.
- If the app fails locally with database errors, confirm PostgreSQL is running and the `DB_*` values match.
- If Docker Compose starts PostgreSQL but the app cannot connect, check `docker compose logs postgres` and `docker compose logs app`.
- If Kubernetes probes fail, check `/actuator/health`, `/actuator/health/liveness`, and `/actuator/health/readiness`.
- If image pull fails in Kubernetes, check `image.repository`, `image.tag`, and registry credentials.
- If Argo CD is not syncing, verify the repo URL, chart path, namespace, and image values.
- If ingress does not work, verify the installed ingress controller and `ingress.className`.
- If LocalStack bootstrap fails, confirm `http://localhost:4566/_localstack/health` is reachable and the AWS CLI or `awslocal` is installed.
