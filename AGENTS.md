# AGENTS.md

## What this repository is

Enterprise DevOps Blogging Platform (EDBP): a Spring Boot 3.5.14 application on Java 17 (Thymeleaf, Spring Security, JPA, Maven wrapper) packaged for Docker, Kubernetes and Jenkins. The image is a multi-stage build on `eclipse-temurin:17-jdk-alpine` then `17-jre-alpine`, running as non-root `spring` (uid 1000) on port 8080. Local runs use Docker Compose with PostgreSQL; `kubernetes/helm/enterprise-devops-blogging-platform` is the chart, `kubernetes/examples` holds placeholder manifests, `kubernetes/argocd` the Argo CD wiring, and the Makefile drives LocalStack, kind, minikube and Helm flows. CI on GitHub is `.github/workflows/ci.yml` (validation only: tests, package, Docker build, Helm lint/template). The `Jenkinsfile` remains as a self-hosted alternative.

## Hard rules

- CI is Jenkins. Do not add `.gitlab-ci.yml` or `.github/workflows` without asking; the Jenkinsfile is the pipeline.
- Two placeholders are still unfilled and must not be copied further: `org.opencontainers.image.source` in the `Dockerfile` and `GITHUB_REPO_URL` in `.env.example` both say `https://github.com/YOUR_USERNAME/YOUR_REPO_NAME.git`. Replace them with the real URL rather than duplicating the stub.
- Every credential is a placeholder: `DB_PASSWORD=change_me` in Compose and `.env.example`, `POSTGRES_PASSWORD=replace-me`, `AWS_ACCESS_KEY_ID=test` for LocalStack. Never commit a real value or a `.env`.
- `archive/` holds superseded material (an older AWS EKS Terraform attempt). Read it if useful; do not resurrect it or edit it as part of current work.
- `kubernetes/examples/*.yaml` are templates. Keep them free of real hosts, passwords and account ids.
- Java version 17 appears in three places (pom.xml, both Dockerfile stages). Changing one alone breaks the build.

## Commands

- Tests: `./mvnw -B test`
- Package: `./mvnw -B -DskipTests package`
- Image: `make docker-build` (which runs `docker build -t $(APP_NAME):local .`)
- Local stack: `docker compose up -d` (postgres then app; app waits on `condition: service_healthy` and its own healthcheck reads `/actuator/health`)
- Helm: `helm lint kubernetes/helm/enterprise-devops-blogging-platform`, then render before claiming a change works
- Local Kubernetes: `make kind-create`, `make kind-load-image`, or `make helm-localstack-install` (which runs `scripts/local/kubernetes-deploy.sh`)
- Start with `make help` for the full target list; prefer a target over a hand-typed docker or kubectl command.

## CI: Jenkins stages and their local equivalents

| Stage | Local equivalent |
| --- | --- |
| Prepare | `./mvnw -B -DskipTests package` once to confirm the wrapper and dependencies resolve |
| Maven Test | `./mvnw -B test` |
| Maven Package | `./mvnw -B -DskipTests package` |
| SonarQube Analysis | needs a SonarQube server and token; skip it and say so |
| Docker Build | `make docker-build` |
| Helm Validate | `helm lint` plus `helm template` on the chart |
| Trivy Filesystem Scan | `trivy fs .` with the same severity threshold the Jenkinsfile uses |

## Code Review Rules

- `java.version` stays 17 in `pom.xml` and both Dockerfile stages move together.
- The runtime stage keeps `USER spring` (uid 1000) and never gains a build tool.
- The Compose healthcheck on `/actuator/health` stays, and the app service keeps `depends_on` the postgres health condition.
- New environment variables belong in `.env.example` with an empty or placeholder value.
- Jenkinsfile changes must keep the Trivy and SonarQube stages and must not add credential literals; Jenkins credentials are referenced by id.
- Chart changes get rendered (`helm template`) for the values files in use before anyone claims they work.

## Before opening a pull request

Run `$pre-merge-java-container-review`.
