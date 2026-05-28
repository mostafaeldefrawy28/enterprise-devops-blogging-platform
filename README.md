# Mostafa Mansor ElDefrawy Blogging App

<div align="center">
  <h1>MME</h1>
  <h2>Mostafa Mansor ElDefrawy Blogging App</h2>
  <p>Spring Boot blogging application packaged for Docker, Amazon ECR, AWS EKS, Helm, Argo CD, and Jenkins.</p>
</div>

![Mostafa Mansor ElDefrawy Blogging App](Images/blogapp.gif)

## Author

Author: Mostafa Mansor ElDefrawy

Owner: Mostafa Mansor ElDefrawy

## Project Overview

This repository contains a Spring Boot 3.5.14 blogging application with Thymeleaf, Spring Security, Spring Data JPA, Actuator health endpoints, Docker packaging, Jenkins CI/CD, Helm deployment, Argo CD GitOps, and Terraform files for AWS EKS infrastructure.

The application uses PostgreSQL for real runtime environments. H2 is kept only for tests.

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
- Amazon ECR
- Kubernetes on AWS EKS
- Helm
- Argo CD
- Jenkins
- SonarQube
- Trivy
- Terraform

## Project Details

- Maven groupId: `com.mostafa.blogging`
- Maven artifactId: `mostafa-mansor-eldefrawy-blogging-app`
- Spring application name: `mostafa-mansor-eldefrawy-blogging-app`
- Java package: `com.example.twitterapp`
- Main class: `MostafaBloggingAppApplication`
- Runtime configuration: `src/main/resources/application.yml`
- Test profile: `src/test/resources/application-test.yml`
- Docker image name: `mostafa-mansor-blogging-app`
- ECR image placeholder: `AWS_ACCOUNT_ID.dkr.ecr.AWS_REGION.amazonaws.com/mostafa-mansor-blogging-app:latest`
- Helm chart: `helm/mostafa-mansor-blogging-app`
- Argo CD Application: `argocd/application.yaml`
- Terraform EKS files: `EKS_Terraform/`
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

The app is configured with profiles:

- `local`: local development with PostgreSQL on `localhost`.
- `docker`: Docker Compose, app connects to the `postgres` service.
- `k8s`: Kubernetes/EKS runtime.
- `test`: tests use H2.

Runtime environment variables:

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

No real passwords should be committed. Copy `.env.example` to `.env` for local Docker Compose values.

## Local Run With Maven

Start a PostgreSQL database first, then run:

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

Docker Compose starts:

- `postgres`: PostgreSQL 16 with a health check.
- `app`: Spring Boot app on port `8080`.

## Docker Image

Build locally:

```bash
docker build -t mostafa-mansor-blogging-app:local .
```

Build for ECR:

```bash
docker build -t AWS_ACCOUNT_ID.dkr.ecr.AWS_REGION.amazonaws.com/mostafa-mansor-blogging-app:latest .
```

Push to ECR:

```bash
aws ecr get-login-password --region AWS_REGION \
  | docker login --username AWS --password-stdin AWS_ACCOUNT_ID.dkr.ecr.AWS_REGION.amazonaws.com

aws ecr create-repository \
  --repository-name mostafa-mansor-blogging-app \
  --region AWS_REGION

docker push AWS_ACCOUNT_ID.dkr.ecr.AWS_REGION.amazonaws.com/mostafa-mansor-blogging-app:latest
```

If Terraform is extended to create ECR later, skip the manual `aws ecr create-repository` command.

## Deploy With Helm

The active Kubernetes deployment path is Helm. Do not deploy raw Kubernetes YAML in parallel with the Helm chart.

Render the chart:

```bash
helm lint helm/mostafa-mansor-blogging-app
helm template mostafa-mansor-blogging-app helm/mostafa-mansor-blogging-app
```

Deploy:

```bash
helm upgrade --install mostafa-mansor-blogging-app helm/mostafa-mansor-blogging-app \
  --namespace blogging \
  --create-namespace \
  -f helm/mostafa-mansor-blogging-app/values-prod.yaml \
  --set image.repository=AWS_ACCOUNT_ID.dkr.ecr.AWS_REGION.amazonaws.com/mostafa-mansor-blogging-app \
  --set image.tag=latest
```

Create the database password secret before production deployment:

```bash
kubectl create secret generic mostafa-mansor-blogging-app-db \
  --namespace blogging \
  --from-literal=DB_PASSWORD='replace-me'
```

## Deploy to AWS EKS Using Argo CD

Argo CD does not replace EKS. EKS is the Kubernetes cluster. Argo CD is the GitOps controller that syncs the Helm chart into the EKS cluster.

Deployment flow:

- Terraform creates the AWS EKS cluster.
- Docker builds the Spring Boot application image.
- The image is pushed to Amazon ECR.
- Helm values reference the ECR image.
- Argo CD watches the GitHub repository.
- Argo CD syncs the `helm/mostafa-mansor-blogging-app` chart into EKS.
- Any change pushed to GitHub can be automatically deployed by Argo CD.

Connect kubectl to EKS:

```bash
aws eks update-kubeconfig --region AWS_REGION --name EKS_CLUSTER_NAME
```

Install Argo CD:

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

Apply the Argo CD Application:

```bash
kubectl apply -f argocd/application.yaml
```

Open Argo CD UI:

```bash
kubectl port-forward svc/argocd-server -n argocd 8081:443
```

Argo CD UI:

```text
https://localhost:8081
```

Before applying `argocd/application.yaml`, replace:

- `YOUR_GITHUB_REPO_URL`
- `YOUR_TARGET_NAMESPACE`
- `YOUR_CLUSTER_SERVER`

For in-cluster Argo CD, `YOUR_CLUSTER_SERVER` is usually:

```text
https://kubernetes.default.svc
```

Validate:

```bash
kubectl apply --dry-run=client -f argocd/application.yaml
```

## Jenkins CI/CD

Jenkins remains the main CI/CD tool. The pipeline performs:

- Checkout
- Environment variable validation
- Maven clean compile
- Maven test
- SonarQube analysis
- Quality Gate
- Trivy filesystem scan
- Maven package
- Docker build
- Trivy image scan
- Login to AWS ECR
- Push Docker image to ECR
- Generate Helm image values
- Validate Helm/Kubernetes manifests
- Apply or register Argo CD Application
- Verify Argo CD Application
- Optional smoke test against `/actuator/health`
- Archive reports and send email notification

Required Jenkins tools/plugins:

- JDK tool named `jdk17`
- Sonar scanner tool named `sonar-scanner`
- SonarQube server config named `sonar`
- Sonar token credential ID `sonar-token`
- Docker CLI available on the agent
- AWS CLI available on the agent
- kubectl available on the agent
- Helm available on the agent
- Trivy available on the agent
- Email Extension plugin if email notifications are used

Required Jenkins environment variables:

```bash
AWS_ACCOUNT_ID=123456789012
AWS_REGION=ap-southeast-1
ECR_REPOSITORY=mostafa-mansor-blogging-app
EKS_CLUSTER_NAME=mostafa-mansor-eldefrawy-cluster
GITHUB_REPO_URL=https://github.com/YOUR_USERNAME/YOUR_REPO_NAME.git
TARGET_NAMESPACE=blogging
```

Optional Jenkins environment variables:

```bash
SMOKE_TEST_URL=http://your-load-balancer-or-ingress
EMAIL_RECIPIENTS=mostafa.mansor.eldefrawy@example.com
```

Jenkins AWS credentials should be configured using the standard AWS CLI environment on the agent, an instance profile, or Jenkins credentials that export `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`.

## Terraform EKS

Terraform files are in `EKS_Terraform/`. They are the infrastructure layer and should not be removed when using Argo CD.

Current Terraform creates:

- VPC
- Public subnets
- Internet gateway
- Route table
- Security groups
- EKS cluster
- EKS node group
- IAM roles and policy attachments

Run:

```bash
cd EKS_Terraform
terraform init
terraform plan
terraform apply
aws eks update-kubeconfig --region ap-southeast-1 --name mostafa-mansor-eldefrawy-cluster
```

Terraform currently does not create the ECR repository. Create it separately unless you add an ECR resource:

```bash
aws ecr create-repository \
  --repository-name mostafa-mansor-blogging-app \
  --region ap-southeast-1
```

Terraform variable:

```bash
ssh_key_name=hsms-stg-common
```

Override it with:

```bash
terraform apply -var='ssh_key_name=YOUR_EC2_KEY_PAIR_NAME'
```

## Validation Commands

```bash
git status
./mvnw -version
./mvnw clean test
./mvnw clean package
docker build -t mostafa-mansor-blogging-app:local .
docker compose config
docker compose up -d --build
curl -f http://localhost:8080/actuator/health
docker compose logs app
docker compose down -v
helm lint helm/mostafa-mansor-blogging-app
helm template mostafa-mansor-blogging-app helm/mostafa-mansor-blogging-app
kubectl apply --dry-run=client -f argocd/application.yaml
```

## Troubleshooting

- If Maven cannot find Java, install Java 17 and set `JAVA_HOME`.
- If the app fails locally with database errors, confirm PostgreSQL is running and the `DB_*` values match.
- If Docker Compose starts PostgreSQL but the app cannot connect, check `docker compose logs postgres` and `docker compose logs app`.
- If Kubernetes probes fail, check `/actuator/health`, `/actuator/health/liveness`, and `/actuator/health/readiness`.
- If Argo CD is not syncing, verify the repo URL, chart path, namespace, and image values in `argocd/application.yaml`.
- If EKS nodes cannot pull images, confirm the ECR repository exists and the node role has ECR read access.
- If Jenkins fails before deployment, check required environment variables and installed CLI tools on the agent.
