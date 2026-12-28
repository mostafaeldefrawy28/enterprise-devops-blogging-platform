---
name: pre-merge-java-container-review
description: Pre-merge review for Enterprise DevOps Blogging Platform changes that touch the Dockerfile, Compose, the Helm chart, Kubernetes examples or the Jenkinsfile. Use before opening a pull request, and when asked whether a build, image or deployment change is safe. Skip changes limited to Java application code, templates or styles with no build, chart or pipeline impact.
---

# Pre-merge review (EDBP, Spring Boot + Jenkins)

Read-only. Report findings; do not edit files unless asked.

## Inputs

`git diff --stat origin/main...HEAD` and the diff itself. Review-worthy paths: `Dockerfile`, `.dockerignore`, `docker-compose.yml`, `docker-compose.localstack.yml`, `Jenkinsfile`, `pom.xml`, `Makefile`, `kubernetes/`, `scripts/`, `.env.example`, `.env.localstack.example`.

## Step 1: checks

Run what the diff makes relevant and keep the real output. Name anything that could not run.

- `./mvnw -B test`
- `make docker-build`
- `helm lint kubernetes/helm/enterprise-devops-blogging-platform`
- `helm template` on the chart with the values file the change targets
- `docker compose config --quiet` when Compose changed
- `trivy fs .` when dependencies or the image changed

## Step 2: image and runtime

- Both stages use Java 25 (`eclipse-temurin:25-jdk-alpine`, `25-jre-alpine`) and match `pom.xml`, GitHub Actions and Jenkins.
- Runtime stage still runs `USER spring` (uid 1000) and still copies only the jar.
- No secret or `.env` copied into a layer; no credential in `ENV` or a build arg.
- `EXPOSE 8080` and `SERVER_PORT=8080` still agree with the Compose port mapping and the chart's containerPort.
- The `org.opencontainers.image.source` label is still the `YOUR_USERNAME/YOUR_REPO_NAME` placeholder or is now the real URL. It must not become a third variant.

## Step 3: Compose and local run

- `app` still depends on `postgres` being healthy, and the healthcheck still reads `/actuator/health`.
- `DB_PASSWORD` default stays `change_me` or moves to a required variable; it must not become a real-looking password.
- Ports stay on the documented `SERVER_PORT` mapping; no service gains `network_mode: host`.

## Step 4: Jenkinsfile

- Stages Checkout, Prepare, Maven Test, Maven Package, SonarQube Analysis, Docker Build, Helm Validate, Trivy Filesystem Scan all still exist.
- Credentials are referenced by Jenkins credential id; no literal token, password or registry login added.
- A new stage that deploys must be gated (branch, input, or credential check) rather than running on every build.
- `post` blocks still archive test results and clean the workspace where they did.

## Step 5: Helm and Kubernetes

- Chart templates and values agree; `helm template` proves it for the values file in use.
- `kubernetes/examples/*.yaml` keep placeholders only, and `db-secret.example.yaml` has no real password.
- Namespace and image references match what the Makefile and Jenkinsfile expect.
- `archive/` is untouched.

## Output

| Severity | Finding | File:line | Why it matters | Suggested fix |

Then one line: `safe to open the PR: yes` or `no`.

Verdict rules: any Critical or High finding means `no`. A relevant check that could not run means `no`, naming the tool. Otherwise `yes`, with the checks that ran and the ones skipped.
