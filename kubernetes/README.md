# Standalone Kubernetes Deployment

This folder contains all active Kubernetes deployment assets for Enterprise DevOps Blogging Platform.

The application is stateless. PostgreSQL should be external in production, and database credentials should be supplied through Kubernetes Secrets or an external secrets solution. Do not commit real secrets.

## Folder Structure

```text
kubernetes/
├── README.md
├── helm/
│   └── enterprise-devops-blogging-platform/
├── argocd/
│   ├── application.yaml
│   ├── app-of-apps.yaml
│   ├── applications/
│   └── projects/
└── examples/
    ├── db-secret.example.yaml
    ├── config.example.yaml
    └── ingress-nginx.example.yaml
```

## Prerequisites

- A working Kubernetes cluster.
- `kubectl` configured for the target cluster.
- Helm 3.
- A pushed container image in a registry your cluster can pull from.
- An external PostgreSQL database.
- An ingress controller if ingress is enabled, such as NGINX Ingress, Traefik, HAProxy, or a provider-specific ingress controller.
- Optional: LocalStack when validating local AWS-like registry behavior.

Check your context:

```bash
kubectl config current-context
```

## Configure Image Registry

The default image points to the GitHub Container Registry package published after successful CI on `main`:

```yaml
image:
  repository: ghcr.io/mostafaeldefrawy28/enterprise-devops-blogging-platform
  tag: latest
```

Override it during install:

```bash
--set image.repository=ghcr.io/mostafaeldefrawy28/enterprise-devops-blogging-platform \
--set image.tag=latest
```

If the registry is private, create an image pull secret and set `imagePullSecrets` in values.

## Configure Database

Production uses an external PostgreSQL database. Create the password secret in the target namespace:

```bash
kubectl create namespace enterprise-devops-blogging-prod

kubectl create secret generic enterprise-devops-blogging-platform-db \
  --namespace enterprise-devops-blogging-prod \
  --from-literal=DB_PASSWORD='replace-me'
```

Set database connection values:

```yaml
database:
  host: postgres.example.com
  port: "5432"
  name: blogging_app
  username: blogging_app
  existingSecret: enterprise-devops-blogging-platform-db
  passwordKey: DB_PASSWORD
```

## Deploy With Helm

Validate:

```bash
helm lint kubernetes/helm/enterprise-devops-blogging-platform

helm template enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-prod.yaml \
  --namespace enterprise-devops-blogging-prod
```

Install or upgrade:

```bash
helm upgrade --install enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  --namespace enterprise-devops-blogging-prod \
  --create-namespace \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-prod.yaml \
  --set image.repository=ghcr.io/mostafaeldefrawy28/enterprise-devops-blogging-platform \
  --set image.tag=latest
```

## LocalStack Values

LocalStack does not replace Kubernetes. For local workload validation, run the chart on minikube or kind and use LocalStack only for AWS-like service checks. If your LocalStack edition supports ECR, you can optionally use it as a local AWS-style registry.

Validate the local values file:

```bash
helm lint kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml

helm template enterprise-devops-blogging-platform kubernetes/helm/enterprise-devops-blogging-platform \
  -f kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml \
  --namespace enterprise-devops-blogging-local
```

Deploy locally with the Makefile helpers:

```bash
make localstack-up
make minikube-create
make minikube-load-image
make helm-localstack-install KUBE_LOCAL_PROVIDER=minikube
make helm-localstack-health
```

## Deploy With Argo CD

Argo CD is optional. The single Application selects this repository's `main` branch, `values-prod.yaml`, `blogging-platform`, and the GHCR image. Before applying, set the PostgreSQL endpoint and database CIDR, replace the example ingress and TLS hosts with your domain, and provision database/TLS Secrets in `blogging-platform`. For a private GHCR package, configure an image pull Secret.

The main-only CI publishing job tags images `sha-<full-commit-sha>` and `latest`. Use a published SHA tag for reproducible deployments; the example `latest` uses `Always` but does not itself trigger a rollout of existing pods.

```bash
kubectl create namespace argocd
kubectl apply -f kubernetes/argocd/projects/enterprise-devops-project.yaml
kubectl apply -f kubernetes/argocd/application.yaml
```

Validation note: `kubectl apply --dry-run=client -f kubernetes/argocd/application.yaml` requires the Argo CD `Application` CRD to already exist in the target cluster.

For multi-environment GitOps, use the App-of-Apps entrypoint after creating the expected `develop` branch or selecting the intended dev revision:

```bash
kubectl apply -f kubernetes/argocd/app-of-apps.yaml
```

Use either the single Application or App-of-Apps for a given environment, not both.

## Validate Deployment

```bash
kubectl apply --dry-run=client -f kubernetes/examples/db-secret.example.yaml
kubectl apply --dry-run=client -f kubernetes/examples/config.example.yaml
kubectl apply --dry-run=client -f kubernetes/examples/ingress-nginx.example.yaml
kubectl get pods -n enterprise-devops-blogging-prod
kubectl get svc -n enterprise-devops-blogging-prod
kubectl get ingress -n enterprise-devops-blogging-prod
kubectl logs -n enterprise-devops-blogging-prod deployment/enterprise-devops-blogging-platform
kubectl rollout status -n enterprise-devops-blogging-prod deployment/enterprise-devops-blogging-platform
```

Health endpoints:

```text
/actuator/health
/actuator/health/liveness
/actuator/health/readiness
```

## Troubleshooting

- If pods cannot pull the image, check `image.repository`, `image.tag`, and registry credentials.
- If pods are not ready, check the external PostgreSQL host, port, database name, username, and secret key.
- If ingress does not route traffic, confirm the ingress controller class matches `ingress.className`.
- If NetworkPolicy is enabled, make sure the cluster network plugin enforces it and database egress is allowed.
- If Argo CD does not sync, confirm the repository URL, chart path, namespace, and value files.
