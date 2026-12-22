# Standalone Kubernetes Architecture

This document describes the cloud-neutral Kubernetes architecture for Enterprise DevOps Blogging Platform. The deployment can run on local Kubernetes, kind, minikube, on-prem clusters, or any managed Kubernetes provider.

## Repository Structure

```text
.
├── Dockerfile
├── Jenkinsfile
├── docker-compose.yml
├── kubernetes/
│   ├── README.md
│   ├── helm/
│   │   └── enterprise-devops-blogging-platform/
│   ├── argocd/
│   └── examples/
└── docs/
    └── standalone-kubernetes-architecture.md
```

## Deployment Flow

```mermaid
flowchart LR
  Dev[Developer Push] --> Jenkins[Jenkins Pipeline]
  Jenkins --> Checks[Maven Tests, SonarQube, Trivy]
  Checks --> Image[Docker Image]
  Image --> Registry[Container Registry]
  Jenkins --> Helm[Helm Lint and Template]
  Registry --> Cluster[Kubernetes Cluster]
  Helm --> Cluster
  Cluster --> Pods[Stateless Spring Boot Pods]
  Pods --> DB[(External PostgreSQL)]
```

## GitOps Flow

```mermaid
flowchart TD
  Git[Git Repository] --> Argo[Argo CD]
  Argo --> Project[AppProject]
  Argo --> Apps[dev / staging / production Applications]
  Apps --> Chart[kubernetes/helm Chart]
  Chart --> Workloads[Deployment, Service, Ingress, HPA, PDB, NetworkPolicy]
```

## Architectural Decisions

- Kubernetes is a standalone deployment layer, not tied to a specific cloud.
- Helm is the primary deployment method.
- Argo CD is optional for GitOps delivery.
- LocalStack is optional for local AWS-like service emulation and does not replace Kubernetes.
- The Spring Boot application is stateless.
- Production PostgreSQL is external to the application chart.
- The chart does not create application PersistentVolumeClaims by default.
- Service type is `ClusterIP`; external access is handled by an ingress controller.
- Ingress is generic and defaults to `nginx`, but can be changed to Traefik, HAProxy, or another ingress class.
- Probes use Spring Boot Actuator:
  - `/actuator/health`
  - `/actuator/health/liveness`
  - `/actuator/health/readiness`
- Rolling updates use `maxUnavailable: 0` and `maxSurge: 1`.
- HPA, PDB, NetworkPolicy, anti-affinity, topology spread, and resource requests/limits are part of the chart.
- Secrets are referenced through an existing Kubernetes Secret by default.

## Helm Environments

- `values.yaml`: shared defaults.
- `values-dev.yaml`: smaller local/dev settings.
- `values-staging.yaml`: production-like settings at smaller scale.
- `values-prod.yaml`: production defaults with HPA, PDB, TLS-ready ingress, and NetworkPolicy enabled.
- `values-localstack.yaml`: local Kubernetes settings for minikube or kind while LocalStack provides local AWS-like validation.

Validate:

```bash
helm lint kubernetes/helm/enterprise-devops-blogging-platform
helm template enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-prod.yaml \
  --namespace enterprise-devops-blogging-prod
```

## Runtime Configuration

Container image:

```yaml
image:
  repository: ghcr.io/mostafaeldefrawy28/enterprise-devops-blogging-platform
  tag: latest
```

External database:

```yaml
database:
  host: postgres.example.com
  port: "5432"
  name: blogging_app
  username: blogging_app
  existingSecret: enterprise-devops-blogging-platform-db
  passwordKey: DB_PASSWORD
```

Create the database password secret before deploying:

```bash
kubectl create namespace enterprise-devops-blogging-prod
kubectl create secret generic enterprise-devops-blogging-platform-db \
  --namespace enterprise-devops-blogging-prod \
  --from-literal=DB_PASSWORD='replace-me'
```

## Jenkins CI/CD

Jenkins remains the CI/CD orchestrator:

1. Checkout.
2. Validate registry and Kubernetes variables.
3. Maven compile.
4. Maven tests.
5. SonarQube analysis.
6. Trivy filesystem scan.
7. Maven package.
8. Docker build.
9. Trivy image scan.
10. Push image to a generic container registry.
11. Helm lint and template validation.
12. Register Argo CD Application.
13. Optional Argo CD sync.
14. Optional smoke test.

Required Jenkins variables:

```text
REGISTRY_URL
IMAGE_REPOSITORY
TARGET_NAMESPACE
GITHUB_REPO_URL
```

Optional Jenkins variables:

```text
REGISTRY_CREDENTIALS_ID
REGISTRY_USERNAME
REGISTRY_PASSWORD
IMAGE_TAG
KUBE_CONTEXT
HELM_VALUES_FILE
ARGOCD_SERVER
ARGOCD_AUTH_TOKEN
SMOKE_TEST_URL
```

## Security

- Containers run as non-root.
- Root filesystem is read-only.
- Linux capabilities are dropped.
- Seccomp uses `RuntimeDefault`.
- Service account token automounting is disabled by default.
- RBAC is optional and disabled because the application does not need Kubernetes API access.
- Use Kubernetes Secrets, External Secrets Operator, Sealed Secrets, SOPS, or another approved secret management solution.
- Do not commit real secrets.
- Enforce namespace-level pod security standards where supported.
- Scan source files and container images in CI.

## Observability

Recommended platform components:

- Metrics Server for HPA.
- Prometheus for metrics.
- Grafana for dashboards.
- Alertmanager for alerts.
- Loki, OpenSearch, or another log aggregation platform.
- OpenTelemetry Collector for traces and structured telemetry.

Spring Boot Actuator is already used for health probes. Add a Prometheus registry dependency only when the monitoring stack is ready to scrape application metrics.

## Production Readiness

- Run at least three replicas for production.
- Use HPA for pod scaling.
- Use a production-grade external PostgreSQL service with backups, encryption, and recovery testing.
- Manage schema migrations with Flyway or Liquibase before using `JPA_DDL_AUTO=validate`.
- Use TLS at the ingress layer.
- Use PDBs for node maintenance safety.
- Use NetworkPolicy where supported by the cluster network plugin.
- Store image tags immutably for releases.
- Use Argo CD sync waves and promotion through dev, staging, and production.
