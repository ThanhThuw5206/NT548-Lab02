pipeline {
    agent any

    options {
        skipDefaultCheckout()
        disableConcurrentBuilds()
        timeout(time: 25, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    environment {
        KIND_CLUSTER = 'nt548-lab02'
        SONAR_HOST_URL = 'http://sonarqube:9000'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                script {
                    env.IMAGE_TAG = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
                }
            }
        }

        stage('Test') {
            steps {
                sh '''
                    python3 -m venv .venv
                    .venv/bin/python -m pip install --disable-pip-version-check coverage==7.13.4
                    .venv/bin/coverage run --branch --source=services -m unittest discover -s tests -v
                    .venv/bin/coverage xml
                    .venv/bin/coverage report
                '''
            }
        }

        stage('SonarQube quality gate') {
            steps {
                withCredentials([string(credentialsId: 'sonarqube-token', variable: 'SONAR_TOKEN')]) {
                    sh 'sonar-scanner'
                }
            }
        }

        stage('Build and test Docker images') {
            steps {
                sh 'bash scripts/build-images.sh'
                sh 'bash scripts/test-docker.sh'
            }
        }

        stage('Deploy and test on Kubernetes') {
            steps {
                sh '''
                    KUBECONFIG=$(mktemp)
                    trap 'rm -f "$KUBECONFIG"' EXIT
                    export KUBECONFIG
                    kind get kubeconfig --internal --name "$KIND_CLUSTER" > "$KUBECONFIG"
                    bash scripts/deploy-kind.sh
                '''
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'coverage.xml', allowEmptyArchive: true
        }
    }
}
