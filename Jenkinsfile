pipeline {
    agent any

    options {
        timestamps()
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    parameters {
        booleanParam(name: 'RUN_DOCKER_BUILD', defaultValue: false, description: 'Build the Docker image if Docker is available.')
        booleanParam(name: 'RUN_HELM_VALIDATE', defaultValue: true, description: 'Lint and render the Helm chart if Helm is available.')
        booleanParam(name: 'RUN_TRIVY_SCAN', defaultValue: false, description: 'Run Trivy filesystem scan if Trivy is available.')
        booleanParam(name: 'RUN_LOCALSTACK_COMPOSE', defaultValue: false, description: 'Run Docker Compose + LocalStack smoke test.')
        booleanParam(name: 'PUSH_IMAGE', defaultValue: false, description: 'Push Docker image. Requires registry login/credentials.')
        string(name: 'IMAGE_TAG_OVERRIDE', defaultValue: '', description: 'Optional Docker image tag.')
    }

    environment {
        APP_NAME = 'enterprise-devops-blogging-platform'
        JAVA17_HOME = '/usr/lib/jvm/java-17-openjdk-amd64'
        HELM_CHART_PATH = 'kubernetes/helm/enterprise-devops-blogging-platform'
        HELM_VALUES_FILE = 'kubernetes/helm/enterprise-devops-blogging-platform/values-localstack.yaml'
        IMAGE_REPOSITORY = 'enterprise-devops-blogging-platform'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Prepare') {
            steps {
                script {
                    env.ACTIVE_JAVA_HOME = sh(
                        script: '''
                            set -eu
                            for candidate in "$JAVA17_HOME" /usr/lib/jvm/java-17-openjdk-amd64 /usr/lib/jvm/temurin-17-jdk-amd64 /opt/java/openjdk; do
                              if [ -x "$candidate/bin/java" ]; then
                                major="$("$candidate/bin/java" -version 2>&1 | awk -F'[".]' '/version/ {print $2; exit}')"
                                if [ "$major" = "17" ]; then
                                  echo "$candidate"
                                  exit 0
                                fi
                              fi
                            done

                            if command -v java >/dev/null 2>&1; then
                              major="$(java -version 2>&1 | awk -F'[".]' '/version/ {print $2; exit}')"
                              if [ "$major" = "17" ]; then
                                java_bin="$(readlink -f "$(command -v java)")"
                                dirname "$(dirname "$java_bin")"
                                exit 0
                              fi
                            fi

                            echo "$JAVA17_HOME"
                        ''',
                        returnStdout: true
                    ).trim()
                }
                sh '''
                    set -eu
                    mkdir -p build/reports

                    export JAVA_HOME="$ACTIVE_JAVA_HOME"
                    export PATH="$JAVA_HOME/bin:$PATH"

                    echo "JAVA_HOME=${JAVA_HOME:-not-set}"
                    which java
                    java -version

                    java_major="$(java -version 2>&1 | awk -F'[".]' '/version/ {print $2; exit}')"
                    if [ "$java_major" != "17" ]; then
                      echo "Java 17 is required. Install it or set JAVA17_HOME to the correct JDK path." >&2
                      echo "Current Java major version: ${java_major:-unknown}" >&2
                      exit 1
                    fi

                    chmod +x ./mvnw
                    ./mvnw -version
                '''
                script {
                    env.GIT_COMMIT_SHORT = sh(script: 'git rev-parse --short=8 HEAD', returnStdout: true).trim()
                    env.IMAGE_TAG_EFFECTIVE = params.IMAGE_TAG_OVERRIDE?.trim() ?: "${env.BUILD_NUMBER}-${env.GIT_COMMIT_SHORT}"
                    env.IMAGE_URI = "${env.IMAGE_REPOSITORY}:${env.IMAGE_TAG_EFFECTIVE}"
                }
            }
        }

        stage('Maven Test') {
            steps {
                sh '''
                    set -eu
                    export JAVA_HOME="$ACTIVE_JAVA_HOME"
                    export PATH="$JAVA_HOME/bin:$PATH"
                    ./mvnw -B clean test
                '''
            }
            post {
                always {
                    archiveArtifacts artifacts: 'target/surefire-reports/*.xml,target/site/jacoco/**/*', allowEmptyArchive: true
                }
            }
        }

        stage('Maven Package') {
            steps {
                sh '''
                    set -eu
                    export JAVA_HOME="$ACTIVE_JAVA_HOME"
                    export PATH="$JAVA_HOME/bin:$PATH"
                    ./mvnw -B -DskipTests package
                '''
            }
        }

        stage('Docker Build') {
            when {
                expression { return params.RUN_DOCKER_BUILD }
            }
            steps {
                sh '''
                    set -eu
                    if command -v docker >/dev/null 2>&1; then
                      docker build -t "$IMAGE_URI" .
                    else
                      echo "Docker CLI is not installed on this Jenkins agent; skipping Docker build."
                    fi
                '''
            }
        }

        stage('Helm Validate') {
            when {
                expression { return params.RUN_HELM_VALIDATE }
            }
            steps {
                sh '''
                    set -eu
                    if command -v helm >/dev/null 2>&1; then
                      helm lint "$HELM_CHART_PATH" -f "$HELM_VALUES_FILE"
                      helm template "$APP_NAME" "$HELM_CHART_PATH" -f "$HELM_VALUES_FILE" > build/helm-rendered.yaml
                    else
                      echo "Helm is not installed on this Jenkins agent; skipping Helm validation."
                    fi
                '''
            }
        }

        stage('Trivy Filesystem Scan') {
            when {
                expression { return params.RUN_TRIVY_SCAN }
            }
            steps {
                sh '''
                    set -eu
                    if command -v trivy >/dev/null 2>&1; then
                      trivy fs --severity HIGH,CRITICAL --ignore-unfixed --format table --output build/reports/trivy-fs-report.txt .
                    else
                      echo "Trivy is not installed on this Jenkins agent; skipping Trivy scan."
                    fi
                '''
            }
        }

        stage('LocalStack Compose Smoke Test') {
            when {
                expression { return params.RUN_LOCALSTACK_COMPOSE }
            }
            steps {
                sh '''
                    set -eu
                    if ! command -v docker >/dev/null 2>&1; then
                      echo "Docker CLI is not installed; skipping LocalStack compose smoke test."
                      exit 0
                    fi

                    cleanup() {
                      docker compose -f docker-compose.yml -f docker-compose.localstack.yml down -v || true
                    }
                    trap cleanup EXIT

                    docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d --build

                    for i in $(seq 1 40); do
                      if curl -fsS http://localhost:8080/actuator/health; then
                        exit 0
                      fi
                      sleep 3
                    done

                    docker compose -f docker-compose.yml -f docker-compose.localstack.yml logs --tail=120 app
                    exit 1
                '''
            }
        }

        stage('Push Image') {
            when {
                expression { return params.PUSH_IMAGE }
            }
            steps {
                sh '''
                    set -eu
                    if ! command -v docker >/dev/null 2>&1; then
                      echo "Docker CLI is not installed; cannot push image."
                      exit 1
                    fi
                    docker push "$IMAGE_URI"
                '''
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'target/*.jar,build/**/*.yaml,build/reports/**/*', allowEmptyArchive: true
            echo "Build result: ${currentBuild.currentResult}"
            echo "Image: ${env.IMAGE_URI ?: 'not built'}"
        }
    }
}
