pipeline {
    agent any

    tools {
        jdk 'jdk17'
    }

    environment {
        SCANNER_HOME = tool 'sonar-scanner'
        HELM_CHART_PATH = 'helm/mostafa-mansor-blogging-app'
        ARGOCD_NAMESPACE = 'argocd'
        ARGOCD_APP_NAME = 'mostafa-mansor-blogging-app'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Validate Environment Variables') {
            steps {
                script {
                    def required = [
                        'AWS_ACCOUNT_ID',
                        'AWS_REGION',
                        'ECR_REPOSITORY',
                        'EKS_CLUSTER_NAME',
                        'GITHUB_REPO_URL',
                        'TARGET_NAMESPACE'
                    ]
                    def missing = required.findAll { !env[it]?.trim() }
                    if (missing) {
                        error "Missing required environment variables: ${missing.join(', ')}"
                    }

                    env.GIT_COMMIT_SHORT = sh(
                        script: 'git rev-parse --short=8 HEAD',
                        returnStdout: true
                    ).trim()
                    env.IMAGE_TAG = "${env.BUILD_NUMBER}-${env.GIT_COMMIT_SHORT}"
                    env.ECR_REGISTRY = "${env.AWS_ACCOUNT_ID}.dkr.ecr.${env.AWS_REGION}.amazonaws.com"
                    env.IMAGE_REPOSITORY = "${env.ECR_REGISTRY}/${env.ECR_REPOSITORY}"
                    env.IMAGE_URI = "${env.IMAGE_REPOSITORY}:${env.IMAGE_TAG}"
                    env.LATEST_IMAGE_URI = "${env.IMAGE_REPOSITORY}:latest"
                }
            }
        }

        stage('Maven Clean Compile') {
            steps {
                sh './mvnw -B clean compile'
            }
        }

        stage('Maven Test') {
            steps {
                sh './mvnw -B test'
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'target/surefire-reports/*.xml'
                }
            }
        }

        stage('SonarQube Analysis') {
            steps {
                withSonarQubeEnv('sonar') {
                    sh '''
                        $SCANNER_HOME/bin/sonar-scanner \
                          -Dsonar.projectName="Mostafa Mansor ElDefrawy Blogging App" \
                          -Dsonar.projectKey=mostafa-mansor-eldefrawy-blogging-app \
                          -Dsonar.sources=src/main/java \
                          -Dsonar.tests=src/test/java \
                          -Dsonar.java.binaries=target/classes
                    '''
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true, credentialsId: 'sonar-token'
                }
            }
        }

        stage('Trivy Filesystem Scan') {
            steps {
                sh 'trivy fs --format table --output trivy-fs-report.html .'
            }
        }

        stage('Maven Package') {
            steps {
                sh './mvnw -B clean package'
            }
        }

        stage('Docker Build') {
            steps {
                sh 'docker build -t "$IMAGE_URI" .'
            }
        }

        stage('Trivy Image Scan') {
            steps {
                sh 'trivy image --format table --output trivy-image-report.html "$IMAGE_URI"'
            }
        }

        stage('Login to AWS ECR') {
            steps {
                sh 'aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"'
            }
        }

        stage('Push Docker Image to ECR') {
            steps {
                sh '''
                    docker push "$IMAGE_URI"
                    if [ "${BRANCH_NAME:-}" = "main" ] || [ "${GIT_BRANCH:-}" = "origin/main" ]; then
                      docker tag "$IMAGE_URI" "$LATEST_IMAGE_URI"
                      docker push "$LATEST_IMAGE_URI"
                    else
                      echo "Skipping latest tag because this is not the main branch."
                    fi
                '''
            }
        }

        stage('Update Helm Image Values') {
            steps {
                sh '''
                    mkdir -p build
                    cat > build/helm-image-values.yaml <<EOF
image:
  repository: ${IMAGE_REPOSITORY}
  tag: ${IMAGE_TAG}
EOF
                '''
            }
        }

        stage('Validate Helm and Kubernetes Manifests') {
            steps {
                sh '''
                    helm lint "$HELM_CHART_PATH" \
                      -f "$HELM_CHART_PATH/values-prod.yaml" \
                      -f build/helm-image-values.yaml
                    helm template "$ARGOCD_APP_NAME" "$HELM_CHART_PATH" \
                      -f "$HELM_CHART_PATH/values-prod.yaml" \
                      -f build/helm-image-values.yaml \
                      --namespace "$TARGET_NAMESPACE" > helm-rendered.yaml
                '''
            }
        }

        stage('Apply or Register Argo CD Application') {
            steps {
                sh '''
                    aws eks update-kubeconfig --region "$AWS_REGION" --name "$EKS_CLUSTER_NAME"
                    kubectl create namespace "$ARGOCD_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
                    sed \
                      -e "s|YOUR_GITHUB_REPO_URL|$GITHUB_REPO_URL|g" \
                      -e "s|YOUR_CLUSTER_SERVER|https://kubernetes.default.svc|g" \
                      -e "s|YOUR_TARGET_NAMESPACE|$TARGET_NAMESPACE|g" \
                      argocd/application.yaml | kubectl apply -f -
                '''
            }
        }

        stage('Verify Argo CD Application') {
            steps {
                sh 'kubectl get application "$ARGOCD_APP_NAME" -n "$ARGOCD_NAMESPACE"'
            }
        }

        stage('Optional Smoke Test') {
            steps {
                sh '''
                    if [ -n "${SMOKE_TEST_URL:-}" ]; then
                      curl -fsS "$SMOKE_TEST_URL/actuator/health"
                    else
                      echo "SMOKE_TEST_URL is not set; skipping external smoke test."
                    fi
                '''
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'trivy-*.html,helm-rendered.yaml,build/*.yaml', allowEmptyArchive: true
            script {
                def pipelineStatus = currentBuild.currentResult ?: 'UNKNOWN'
                def recipients = env.EMAIL_RECIPIENTS ?: 'mostafa.mansor.eldefrawy@example.com'
                emailext(
                    subject: "${env.JOB_NAME} - Build ${env.BUILD_NUMBER} - ${pipelineStatus}",
                    body: "Pipeline status: ${pipelineStatus}\nBuild URL: ${env.BUILD_URL}",
                    to: recipients,
                    mimeType: 'text/plain',
                    attachmentsPattern: 'trivy-*.html'
                )
            }
        }
    }
}
