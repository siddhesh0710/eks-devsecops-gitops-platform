pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 30, unit: 'MINUTES')
    }

    triggers {
        githubPush()
    }

    environment {
        // Replace these values with your lowercase GitHub owner/repository.
        IMAGE_REPO = 'ghcr.io/YOUR_GITHUB_USERNAME/eks-devsecops-gitops-platform'
        GITHUB_REPOSITORY = 'YOUR_GITHUB_USERNAME/eks-devsecops-gitops-platform'
        TRIVY_IMAGE = 'aquasecurity/trivy:0.77.0'
    }

    stages {
        stage('Checkout and prepare') {
            steps {
                checkout scm
                script {
                    env.SKIP_PIPELINE = sh(
                        script: "git log -1 --pretty=%B | grep -F '[skip ci]' >/dev/null && echo true || echo false",
                        returnStdout: true
                    ).trim()
                    env.GIT_SHA = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
                    env.IMAGE_TAG = "${env.BUILD_NUMBER}-${env.GIT_SHA}"
                    echo "Commit: ${env.GIT_SHA}; image tag: ${env.IMAGE_TAG}; skip: ${env.SKIP_PIPELINE}"
                }
            }
        }

        stage('Unit tests') {
            when { expression { env.SKIP_PIPELINE != 'true' } }
            steps {
                sh '''#!/bin/sh
                    set -eu
                    python3 -m venv .venv
                    .venv/bin/pip install --disable-pip-version-check -r app/requirements-dev.txt
                    PYTHONPATH=app .venv/bin/pytest app/tests -q \
                      --junitxml=test-results.xml \
                      --cov=app/src --cov-report=xml:coverage.xml
                '''
            }
            post {
                always {
                    junit testResults: 'test-results.xml', allowEmptyResults: true
                }
            }
        }

        stage('SonarQube analysis') {
            when { expression { env.SKIP_PIPELINE != 'true' } }
            steps {
                script {
                    def scannerHome = tool 'SonarScanner'
                    withSonarQubeEnv('SonarQube') {
                        sh "${scannerHome}/bin/sonar-scanner"
                    }
                }
            }
        }

        stage('SonarQube quality gate') {
            when { expression { env.SKIP_PIPELINE != 'true' } }
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Build container image') {
            when { expression { env.SKIP_PIPELINE != 'true' } }
            steps {
                sh '''#!/bin/sh
                    set -eu
                    docker build --pull \
                      --build-arg VCS_URL="https://github.com/$GITHUB_REPOSITORY" \
                      --file app/Dockerfile \
                      --tag "$IMAGE_REPO:$IMAGE_TAG" \
                      app
                '''
            }
        }

        stage('Trivy critical vulnerability scan') {
            when { expression { env.SKIP_PIPELINE != 'true' } }
            steps {
                sh '''#!/bin/sh
                    set -eu
                    docker run --rm \
                      -v /var/run/docker.sock:/var/run/docker.sock \
                      -v trivy-cache:/root/.cache/ \
                      -e DOCKER_HOST=unix:///var/run/docker.sock \
                      "$TRIVY_IMAGE" image \
                      --exit-code 1 \
                      --severity CRITICAL \
                      "$IMAGE_REPO:$IMAGE_TAG"
                '''
            }
        }

        stage('Publish versioned image to GHCR') {
            when {
                allOf {
                    expression { env.SKIP_PIPELINE != 'true' }
                    expression { env.BRANCH_NAME == 'main' }
                }
            }
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'ghcr-credentials',
                    usernameVariable: 'GHCR_USER',
                    passwordVariable: 'GHCR_TOKEN'
                )]) {
                    sh '''#!/bin/sh
                        set -eu
                        echo "$GHCR_TOKEN" | docker login ghcr.io \
                          --username "$GHCR_USER" --password-stdin
                        docker tag "$IMAGE_REPO:$IMAGE_TAG" "$IMAGE_REPO:latest"
                        docker push "$IMAGE_REPO:$IMAGE_TAG"
                        docker push "$IMAGE_REPO:latest"
                        docker logout ghcr.io
                    '''
                }
            }
        }

        stage('Update GitOps image tag') {
            when {
                allOf {
                    expression { env.SKIP_PIPELINE != 'true' }
                    expression { env.BRANCH_NAME == 'main' }
                }
            }
            steps {
                withCredentials([string(credentialsId: 'github-write-token', variable: 'GITHUB_TOKEN')]) {
                    sh '''#!/bin/sh
                        set -eu
                        python3 scripts/update_image_tag.py \
                          --file charts/demo-app/values.yaml \
                          --repository "$IMAGE_REPO" \
                          --tag "$IMAGE_TAG"

                        git config user.name "jenkins-bot"
                        git config user.email "jenkins-bot@users.noreply.github.com"
                        git add charts/demo-app/values.yaml

                        if git diff --cached --quiet; then
                          echo "GitOps image tag did not change; no commit required."
                        else
                          git commit -m "chore(gitops): deploy ${IMAGE_TAG} [skip ci]"
                          ASKPASS_FILE=$(mktemp)
                          trap 'rm -f "$ASKPASS_FILE"' EXIT
                          cat > "$ASKPASS_FILE" <<'ASKPASS_EOF'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\n' 'x-access-token' ;;
  *Password*) printf '%s\n' "$GITHUB_TOKEN" ;;
esac
ASKPASS_EOF
                          chmod 700 "$ASKPASS_FILE"
                          GIT_ASKPASS="$ASKPASS_FILE" GIT_TERMINAL_PROMPT=0 \
                            git push "https://github.com/${GITHUB_REPOSITORY}.git" HEAD:main
                        fi
                    '''
                }
            }
        }
    }

    post {
        always {
            sh 'rm -rf .venv || true'
        }
    }
}
