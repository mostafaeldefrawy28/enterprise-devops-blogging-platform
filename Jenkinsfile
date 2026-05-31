pipeline {
    agent any

    options {
        timestamps()
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    parameters {
        choice(name: 'TARGET_ENV', choices: ['dev', 'staging', 'production'], description: 'Deployment environment.')
        string(name: 'IMAGE_TAG_OVERRIDE', defaultValue: '', description: 'Optional image tag override.')
        booleanParam(name: 'PUSH_LATEST', defaultValue: true, description: 'Push latest tag only from main.')
        booleanParam(name: 'RUN_ARGOCD_SYNC', defaultValue: true, description: 'Run argocd app sync when the CLI and token are configured.')
        string(name: 'ROLLBACK_REVISION', defaultValue: '', description: 'Optional Argo CD history revision to roll back to.')
        string(name: 'SMOKE_TEST_URL_OVERRIDE', defaultValue: '', description: 'Optional public URL for /actuator/health smoke test.')
    }

    environment {
        APP_NAME = 'enterprise-devops-blogging-platform'
        HELM_CHART_PATH = 'kubernetes/helm/enterprise-devops-blogging-platform'
        ARGOCD_NAMESPACE = 'argocd'
        ARGOCD_APP_NAME = 'enterprise-devops-blogging-platform'
        ARGOCD_PROJECT_FILE = 'kubernetes/argocd/projects/enterprise-devops-project.yaml'
        ARGOCD_APPLICATION_FILE = 'kubernetes/argocd/application.yaml'
        SONARQUBE_ENV = 'sonar'
        SONAR_TOKEN_CREDENTIAL_ID = 'sonar-token'
        DEFAULT_REGISTRY_URL = 'registry.gitlab.com'
        DEFAULT_IMAGE_REPOSITORY = 'registry.gitlab.com/defo14/fullstack-blogging-app/enterprise-devops-blogging-platform'
        DEFAULT_GITOPS_REPO_URL = 'https://gitlab.com/defo14/fullstack-blogging-app.git'
        DEFAULT_TARGET_NAMESPACE = 'fullstack-blogging-app'
        JDK_TOOL_NAME = 'jdk17'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Prepare and Validate Environment') {
            steps {
                script {
                    def jdkHome = tool(name: env.JDK_TOOL_NAME, type: 'jdk').trim()
                    env.JDK_HOME = jdkHome

                    env.USE_LOCALSTACK_EFFECTIVE = (env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') ? 'true' : 'false'
                    def localstackMode = env.USE_LOCALSTACK_EFFECTIVE == 'true'
                    if (localstackMode) {
                        env.AWS_REGION = env.AWS_REGION?.trim() ?: env.AWS_DEFAULT_REGION?.trim() ?: 'us-east-1'
                        env.AWS_DEFAULT_REGION = env.AWS_DEFAULT_REGION?.trim() ?: env.AWS_REGION
                        env.AWS_ENDPOINT_URL = env.AWS_ENDPOINT_URL?.trim() ?: 'http://localhost:4566'
                        env.LOCALSTACK_ACCOUNT_ID = env.LOCALSTACK_ACCOUNT_ID?.trim() ?: '000000000000'
                        env.LOCALSTACK_PUSH_IMAGE_EFFECTIVE = (env.LOCALSTACK_PUSH_IMAGE ?: 'false').trim().equalsIgnoreCase('true') ? 'true' : 'false'
                        if (env.LOCALSTACK_PUSH_IMAGE_EFFECTIVE == 'true') {
                            env.REGISTRY_URL = env.REGISTRY_URL?.trim() ?: "${env.LOCALSTACK_ACCOUNT_ID}.dkr.ecr.${env.AWS_REGION}.localhost.localstack.cloud:4566"
                        }
                        env.TARGET_NAMESPACE = env.TARGET_NAMESPACE?.trim() ?: 'enterprise-devops-blogging-local'
                    } else {
                        env.REGISTRY_URL = env.REGISTRY_URL?.trim() ?: env.DEFAULT_REGISTRY_URL
                        env.IMAGE_REPOSITORY = env.IMAGE_REPOSITORY?.trim() ?: env.DEFAULT_IMAGE_REPOSITORY
                        env.GITOPS_REPO_URL = env.GITOPS_REPO_URL?.trim() ?: env.GITHUB_REPO_URL?.trim() ?: env.DEFAULT_GITOPS_REPO_URL
                        env.GITHUB_REPO_URL = env.GITOPS_REPO_URL
                        env.TARGET_NAMESPACE = env.TARGET_NAMESPACE?.trim() ?: env.DEFAULT_TARGET_NAMESPACE
                    }

                    def missing = ''
                    if (localstackMode) {
                        if (!env.TARGET_NAMESPACE?.trim()) {
                            missing = 'TARGET_NAMESPACE'
                        }
                    } else {
                        if (!env.REGISTRY_URL?.trim()) {
                            missing = missing ? "${missing}, REGISTRY_URL" : 'REGISTRY_URL'
                        }
                        if (!env.GITOPS_REPO_URL?.trim()) {
                            missing = missing ? "${missing}, GITOPS_REPO_URL" : 'GITOPS_REPO_URL'
                        }
                        if (!env.TARGET_NAMESPACE?.trim()) {
                            missing = missing ? "${missing}, TARGET_NAMESPACE" : 'TARGET_NAMESPACE'
                        }
                    }
                    if (missing?.trim()) {
                        error "Missing required environment variables: ${missing}"
                    }

                    env.GIT_COMMIT_SHORT = sh(script: 'git rev-parse --short=8 HEAD', returnStdout: true).trim()
                    env.IMAGE_TAG_EFFECTIVE = params.IMAGE_TAG_OVERRIDE?.trim()
                        ?: env.IMAGE_TAG?.trim()
                        ?: "${env.BUILD_NUMBER}-${env.GIT_COMMIT_SHORT}"
                    env.IMAGE_REPOSITORY_EFFECTIVE = env.IMAGE_REPOSITORY?.trim()
                        ?: (localstackMode && env.LOCALSTACK_PUSH_IMAGE_EFFECTIVE != 'true'
                            ? env.APP_NAME
                            : "${env.REGISTRY_URL}/${env.APP_NAME}")
                    env.IMAGE_URI = "${env.IMAGE_REPOSITORY_EFFECTIVE}:${env.IMAGE_TAG_EFFECTIVE}"
                    env.LATEST_IMAGE_URI = "${env.IMAGE_REPOSITORY_EFFECTIVE}:latest"
                    def defaultValuesFile = localstackMode ? 'values-localstack.yaml' : (params.TARGET_ENV == 'production'
                        ? 'values-prod.yaml'
                        : "values-${params.TARGET_ENV}.yaml")
                    env.VALUES_FILE = env.HELM_VALUES_FILE?.trim()
                        ?: "${env.HELM_CHART_PATH}/${defaultValuesFile}"
                    env.HELM_VALUES_BASENAME = env.VALUES_FILE.tokenize('/').last()
                    env.GITOPS_TARGET_REVISION_EFFECTIVE = env.GITOPS_TARGET_REVISION?.trim()
                        ?: (params.TARGET_ENV == 'dev' ? 'develop' : 'main')
                    env.SMOKE_URL = params.SMOKE_TEST_URL_OVERRIDE?.trim() ?: env.SMOKE_TEST_URL

                    withEnv(["JAVA_HOME=${env.JDK_HOME}", "PATH=${env.JDK_HOME}/bin:${env.PATH}"]) {
                        sh '''
                            set -eu
                            export PATH="$JAVA_HOME/bin:$PATH"
                            echo "JAVA_HOME=$JAVA_HOME"
                            which java
                            java -version
                            java_major="$(java -version 2>&1 | awk -F[\\\".] '/version/ {print $2; exit}')"
                            test "$java_major" = "17" || {
                              echo "Java 17 is required on the Jenkins agent. Current major version: ${java_major:-unknown}" >&2
                              exit 1
                            }
                            test -x ./mvnw
                            test -f "$VALUES_FILE"
                            mkdir -p build/reports
                            if [ "${USE_LOCALSTACK_EFFECTIVE:-false}" != "true" ] || [ "${RUN_LOCAL_K8S_VALIDATION:-false}" = "true" ]; then
                              kubectl config current-context
                              if [ -n "${KUBE_CONTEXT:-}" ]; then
                                kubectl config use-context "$KUBE_CONTEXT"
                              fi
                            fi
                        '''
                    }
                }
            }
        }

        stage('Maven Clean Compile') {
            steps {
                script {
                    withEnv(["JAVA_HOME=${env.JDK_HOME}", "PATH=${env.JDK_HOME}/bin:${env.PATH}"]) {
                        sh '''
                            export PATH="$JAVA_HOME/bin:$PATH"
                            java -version
                            ./mvnw -B clean compile
                        '''
                    }
                }
            }
        }

        stage('Test and Filesystem Security') {
            parallel {
                stage('Maven Test') {
                    steps {
                        script {
                            withEnv(["JAVA_HOME=${env.JDK_HOME}", "PATH=${env.JDK_HOME}/bin:${env.PATH}"]) {
                                sh '''
                                    export PATH="$JAVA_HOME/bin:$PATH"
                                    java -version
                                    ./mvnw -B test
                                '''
                            }
                        }
                    }
                    post {
                        always {
                            junit allowEmptyResults: true, testResults: 'target/surefire-reports/*.xml'
                        }
                    }
                }

                stage('Trivy Filesystem Scan') {
                    steps {
                        sh '''
                            trivy fs \
                              --severity HIGH,CRITICAL \
                              --ignore-unfixed \
                              --format table \
                              --output build/reports/trivy-fs-report.txt \
                              --exit-code 1 .
                        '''
                    }
                }
            }
        }

        stage('SonarQube Analysis') {
            steps {
                withSonarQubeEnv(env.SONARQUBE_ENV) {
                    script {
                        withEnv(["JAVA_HOME=${env.JDK_HOME}", "PATH=${env.JDK_HOME}/bin:${env.PATH}"]) {
                            sh '''
                                export PATH="$JAVA_HOME/bin:$PATH"
                                java -version
                                ./mvnw -B sonar:sonar \
                                  -Dsonar.projectKey=enterprise-devops-blogging-platform \
                                  -Dsonar.projectName="Enterprise DevOps Blogging Platform"
                            '''
                        }
                    }
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true, credentialsId: env.SONAR_TOKEN_CREDENTIAL_ID
                }
            }
        }

        stage('Maven Package') {
            steps {
                script {
                    withEnv(["JAVA_HOME=${env.JDK_HOME}", "PATH=${env.JDK_HOME}/bin:${env.PATH}"]) {
                        sh '''
                            export PATH="$JAVA_HOME/bin:$PATH"
                            java -version
                            ./mvnw -B clean package
                        '''
                    }
                }
            }
        }

        stage('Docker Build') {
            steps {
                sh 'docker build -t "$IMAGE_URI" .'
            }
        }

        stage('LocalStack Docker Compose Validation') {
            when {
                expression {
                    return (env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') &&
                        !(env.RUN_LOCALSTACK_COMPOSE_TEST ?: 'true').trim().equalsIgnoreCase('false')
                }
            }
            steps {
                sh '''
                    set -eu
                    cleanup() {
                      docker compose -f docker-compose.yml -f docker-compose.localstack.yml down -v || true
                    }
                    trap cleanup EXIT

                    docker compose -f docker-compose.yml -f docker-compose.localstack.yml config >/tmp/edbp-localstack-compose.yaml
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

        stage('Trivy Image Scan') {
            steps {
                sh '''
                    trivy image \
                      --severity HIGH,CRITICAL \
                      --ignore-unfixed \
                      --format table \
                      --output build/reports/trivy-image-report.txt \
                      --exit-code 1 "$IMAGE_URI"
                '''
            }
        }

        stage('LocalStack Bootstrap') {
            when {
                expression { return (env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') }
            }
            steps {
                sh '''
                    docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d localstack
                    AWS_REGION="${AWS_REGION:-us-east-1}" \
                    AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}" \
                    AWS_ENDPOINT_URL="${AWS_ENDPOINT_URL:-http://localhost:4566}" \
                    LOCALSTACK_CREATE_ECR="${LOCALSTACK_PUSH_IMAGE_EFFECTIVE:-false}" \
                    ECR_REPOSITORY="${APP_NAME}" \
                    scripts/localstack/bootstrap.sh
                '''
            }
        }

        stage('Login to Container Registry') {
            when {
                expression {
                    return !(env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') ||
                        (env.LOCALSTACK_PUSH_IMAGE ?: 'false').trim().equalsIgnoreCase('true')
                }
            }
            steps {
                script {
                    if ((env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true')) {
                        sh '''
                            aws --endpoint-url="${AWS_ENDPOINT_URL:-http://localhost:4566}" \
                              ecr get-login-password \
                              --region "${AWS_REGION:-us-east-1}" |
                              docker login "$REGISTRY_URL" --username AWS --password-stdin
                        '''
                    } else if (env.REGISTRY_CREDENTIALS_ID?.trim()) {
                        withCredentials([usernamePassword(
                            credentialsId: env.REGISTRY_CREDENTIALS_ID,
                            usernameVariable: 'REGISTRY_USERNAME',
                            passwordVariable: 'REGISTRY_PASSWORD'
                        )]) {
                            sh 'printf "%s" "$REGISTRY_PASSWORD" | docker login "$REGISTRY_URL" --username "$REGISTRY_USERNAME" --password-stdin'
                        }
                    } else if (env.REGISTRY_USERNAME?.trim() && env.REGISTRY_PASSWORD?.trim()) {
                        sh 'printf "%s" "$REGISTRY_PASSWORD" | docker login "$REGISTRY_URL" --username "$REGISTRY_USERNAME" --password-stdin'
                    } else {
                        echo 'Registry credentials not configured; assuming the Jenkins agent is already logged in.'
                    }
                }
            }
        }

        stage('Push Docker Image') {
            when {
                expression {
                    return !(env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') ||
                        (env.LOCALSTACK_PUSH_IMAGE ?: 'false').trim().equalsIgnoreCase('true')
                }
            }
            steps {
                sh '''
                    docker push "$IMAGE_URI"
                    if { [ "${BRANCH_NAME:-}" = "main" ] || [ "${GIT_BRANCH:-}" = "origin/main" ]; } && [ "${PUSH_LATEST}" = "true" ]; then
                      docker tag "$IMAGE_URI" "$LATEST_IMAGE_URI"
                      docker push "$LATEST_IMAGE_URI"
                    else
                      echo "Skipping latest tag because this is not a main-branch release."
                    fi
                '''
            }
        }

        stage('Validate Helm and Kubernetes Manifests') {
            steps {
                sh '''
                    cat > build/helm-image-values.yaml <<EOF
image:
  repository: ${IMAGE_REPOSITORY_EFFECTIVE}
  tag: ${IMAGE_TAG_EFFECTIVE}
EOF

                    helm lint "$HELM_CHART_PATH" \
                      -f "$VALUES_FILE" \
                      -f build/helm-image-values.yaml

                    helm template "$APP_NAME" "$HELM_CHART_PATH" \
                      -f "$VALUES_FILE" \
                      -f build/helm-image-values.yaml \
                      --namespace "$TARGET_NAMESPACE" > build/helm-rendered.yaml
                '''
            }
        }

        stage('Register Argo CD Application') {
            when {
                expression {
                    return !(env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') ||
                        (env.RUN_ARGOCD_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true')
                }
            }
            steps {
                sh '''
                    kubectl create namespace "$ARGOCD_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

                    sed \
                      -e "s|YOUR_GITHUB_REPO_URL|$GITHUB_REPO_URL|g" \
                      -e "s|YOUR_TARGET_NAMESPACE|$TARGET_NAMESPACE|g" \
                      "$ARGOCD_PROJECT_FILE" | kubectl apply -f -

                    sed \
                      -e "s|YOUR_GITHUB_REPO_URL|$GITHUB_REPO_URL|g" \
                      -e "s|YOUR_TARGET_NAMESPACE|$TARGET_NAMESPACE|g" \
                      -e "s|GITOPS_TARGET_REVISION|$GITOPS_TARGET_REVISION_EFFECTIVE|g" \
                      -e "s|HELM_VALUES_FILE|$HELM_VALUES_BASENAME|g" \
                      -e "s|IMAGE_REPOSITORY|$IMAGE_REPOSITORY_EFFECTIVE|g" \
                      -e "s|IMAGE_TAG|$IMAGE_TAG_EFFECTIVE|g" \
                      "$ARGOCD_APPLICATION_FILE" | kubectl apply -f -
                '''
            }
        }

        stage('Argo CD Sync and Verify') {
            when {
                expression {
                    return !(env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') ||
                        (env.RUN_ARGOCD_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true')
                }
            }
            steps {
                sh '''
                    kubectl get application "$ARGOCD_APP_NAME" -n "$ARGOCD_NAMESPACE"

                    if [ "${RUN_ARGOCD_SYNC}" = "true" ] && command -v argocd >/dev/null 2>&1 && [ -n "${ARGOCD_SERVER:-}" ] && [ -n "${ARGOCD_AUTH_TOKEN:-}" ]; then
                      argocd app sync "$ARGOCD_APP_NAME" --grpc-web --server "$ARGOCD_SERVER" --auth-token "$ARGOCD_AUTH_TOKEN"
                      argocd app wait "$ARGOCD_APP_NAME" --health --sync --timeout 600 --grpc-web --server "$ARGOCD_SERVER" --auth-token "$ARGOCD_AUTH_TOKEN"
                    else
                      echo "Skipping argocd CLI sync; Application is registered and Argo CD will reconcile from Git."
                    fi
                '''
            }
        }

        stage('Optional Local Kubernetes Validation') {
            when {
                expression {
                    return (env.USE_LOCALSTACK ?: 'false').trim().equalsIgnoreCase('true') &&
                        (env.RUN_LOCAL_K8S_VALIDATION ?: 'false').trim().equalsIgnoreCase('true')
                }
            }
            steps {
                sh '''
                    set -eu
                    docker compose -f docker-compose.yml -f docker-compose.localstack.yml up -d localstack postgres
                    docker tag "$IMAGE_URI" "$APP_NAME:local"

                    if command -v kind >/dev/null 2>&1; then
                      make kind-create kind-load-image helm-localstack-install helm-localstack-health KUBE_LOCAL_PROVIDER=kind
                    elif command -v minikube >/dev/null 2>&1; then
                      make minikube-create minikube-load-image helm-localstack-install helm-localstack-health KUBE_LOCAL_PROVIDER=minikube
                    else
                      echo "Neither kind nor minikube is available; skipping local Kubernetes deployment."
                    fi
                '''
            }
        }

        stage('Optional Smoke Test') {
            steps {
                sh '''
                    if [ -n "${SMOKE_URL:-}" ]; then
                      curl -fsS "$SMOKE_URL/actuator/health"
                    else
                      echo "SMOKE_TEST_URL or SMOKE_TEST_URL_OVERRIDE not set; skipping external smoke test."
                    fi
                '''
            }
        }

        stage('Optional Rollback') {
            when {
                expression { return params.ROLLBACK_REVISION?.trim() }
            }
            steps {
                sh '''
                    if command -v argocd >/dev/null 2>&1 && [ -n "${ARGOCD_SERVER:-}" ] && [ -n "${ARGOCD_AUTH_TOKEN:-}" ]; then
                      argocd app rollback "$ARGOCD_APP_NAME" "$ROLLBACK_REVISION" --grpc-web --server "$ARGOCD_SERVER" --auth-token "$ARGOCD_AUTH_TOKEN"
                    else
                      echo "Rollback requested, but argocd CLI/server/token is not configured on this agent."
                      exit 1
                    fi
                '''
            }
        }
    }

    post {
        always {
            sh '''
                if [ "${USE_LOCALSTACK:-false}" = "true" ]; then
                  docker compose -f docker-compose.yml -f docker-compose.localstack.yml down -v || true
                fi
            '''
            archiveArtifacts artifacts: 'build/reports/*.txt,build/*.yaml,target/*.jar', allowEmptyArchive: true
            script {
                def status = currentBuild.currentResult ?: 'UNKNOWN'
                def recipients = env.EMAIL_RECIPIENTS?.trim()
                if (recipients) {
                    try {
                        emailext(
                            subject: "${env.JOB_NAME} - Build ${env.BUILD_NUMBER} - ${status}",
                            body: "Pipeline status: ${status}\nImage: ${env.IMAGE_URI ?: 'not built'}\nBuild URL: ${env.BUILD_URL}",
                            to: recipients,
                            mimeType: 'text/plain',
                            attachmentsPattern: 'build/reports/*.txt'
                        )
                    } catch (ignored) {
                        echo 'Email notification skipped; SMTP or Email Extension is not configured.'
                    }
                } else {
                    echo 'Email notification skipped; EMAIL_RECIPIENTS is not configured.'
                }
                if (env.SLACK_CHANNEL?.trim()) {
                    try {
                        slackSend channel: env.SLACK_CHANNEL, message: "${env.JOB_NAME} #${env.BUILD_NUMBER}: ${status} - ${env.BUILD_URL}"
                    } catch (ignored) {
                        echo 'Slack notification skipped; plugin or credentials are not configured.'
                    }
                }
            }
        }
    }
}
