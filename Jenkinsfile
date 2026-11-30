pipeline {
  agent any
  options {
    timestamps()
    disableConcurrentBuilds()
    skipDefaultCheckout(true)
  }
  parameters {
      string(name: 'AWS_REGION', defaultValue: 'us-west-2', description: 'Region containing ansible-master')
      string(name: 'SUBNET_ID', defaultValue: 'subnet-07effce394474753c', description: 'Existing subnet ID in master VPC with internet access')
      string(name: 'KEY_PAIR', defaultValue: 'empowernest-lab-key', description: 'AWS EC2 key-pair name (matching Jenkins app-ssh credential)')
      string(name: 'MASTER_PRIVATE_IP', defaultValue: '172.31.43.14', description: 'Private IPv4 address of ansible-master')
      string(name: 'DEMO_CIDR', defaultValue: '136.159.30.185/32', description: 'Your public IPv4/32 for external NodePort access')
  }
  environment {
    DOCKER_REPO = 'docjaisumers/web-project'
    TF_IN_AUTOMATION = 'true'
    AWS_REGION = "${params.AWS_REGION ?: ''}"
    SUBNET_ID = "${params.SUBNET_ID ?: ''}"
    KEY_PAIR = "${params.KEY_PAIR ?: ''}"
    MASTER_PRIVATE_IP = "${params.MASTER_PRIVATE_IP ?: ''}"
    DEMO_CIDR = "${params.DEMO_CIDR ?: ''}"
  }
  stages {
    stage('1 - GitHub Checkout') {
      steps {
        checkout scm
        script {
          env.IMAGE_TAG = sh(script: 'git rev-parse --short=12 HEAD', returnStdout: true).trim()
          env.APP_IMAGE = "${env.DOCKER_REPO}:${env.IMAGE_TAG}"
          echo "Commit image: ${env.APP_IMAGE}"
        }
      }
    }
    stage('2 - Build Application') {
      steps {
        withCredentials([string(credentialsId: 'mapbox-public-token', variable: 'MAPBOX_TOKEN')]) {
          sh '''#!/bin/bash
set -euo pipefail
npm ci
NEXT_PUBLIC_MAPBOX_TOKEN="$MAPBOX_TOKEN" npm run build
'''
        }
      }
    }
    stage('3 - Automated Selenium Testing') {
      steps {
        withCredentials([file(credentialsId: 'empowernest-runtime-env', variable: 'RUNTIME_ENV_FILE')]) {
          sh '''#!/bin/bash
set -euo pipefail
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements-ci.txt
bash scripts/run-selenium-ci.sh
'''
        }
      }
    }
    stage('4 - Docker Build and Push') {
      steps {
        withCredentials([
          usernamePassword(credentialsId: 'dockerhub-login', usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_TOKEN'),
          string(credentialsId: 'mapbox-public-token', variable: 'MAPBOX_TOKEN')
        ]) {
          sh '''#!/bin/bash
set -euo pipefail
set +x
printf '%s' "$DOCKER_TOKEN" | docker login -u "$DOCKER_USER" --password-stdin
trap 'docker logout >/dev/null 2>&1 || true' EXIT
docker build --build-arg NEXT_PUBLIC_MAPBOX_TOKEN="$MAPBOX_TOKEN" \
  -t "$APP_IMAGE" .
docker push "$APP_IMAGE"
'''
        }
      }
    }
    stage('5 - Terraform Creates or Reuses EC2') {
      steps {
        sh '''#!/bin/bash
set -euo pipefail
for value in AWS_REGION SUBNET_ID KEY_PAIR MASTER_PRIVATE_IP DEMO_CIDR; do
    if [ -z "${!value:-}" ]; then
        echo "Missing parameter: $value"
        exit 1
    fi
done
# Terraform state is persistent, NOT inside the Jenkins job workspace.
TF_DIR="$JENKINS_HOME/empowernest-terraform"
mkdir -p "$TF_DIR"
cp infra/terraform/*.tf "$TF_DIR/"
terraform -chdir="$TF_DIR" init -input=false
terraform -chdir="$TF_DIR" validate
terraform -chdir="$TF_DIR" apply -auto-approve -input=false \
  -var="aws_region=$AWS_REGION" \
  -var="subnet_id=$SUBNET_ID" \
  -var="ssh_key_name=$KEY_PAIR" \
  -var="master_private_ip=$MASTER_PRIVATE_IP" \
  -var="demo_cidr=$DEMO_CIDR"
'''
        script {
          env.NODE_PRIVATE_IP = sh(script: 'terraform -chdir="$JENKINS_HOME/empowernest-terraform" output -raw private_ip', returnStdout: true).trim()
          env.NODE_PUBLIC_IP = sh(script: 'terraform -chdir="$JENKINS_HOME/empowernest-terraform" output -raw public_ip', returnStdout: true).trim()
          echo "Terraform EC2: private=${env.NODE_PRIVATE_IP}, public=${env.NODE_PUBLIC_IP}"
        }
      }
    }
    stage('6 - Ansible Configures EC2 and Minikube') {
      steps {
        withCredentials([
          sshUserPrivateKey(credentialsId: 'app-ssh', keyFileVariable: 'APP_KEY'),
          file(credentialsId: 'empowernest-runtime-env', variable: 'RUNTIME_ENV_FILE')
        ]) {
          sh '''#!/bin/bash
set -euo pipefail
printf '[app_nodes]\n%s ansible_user=ubuntu\n' "$NODE_PRIVATE_IP" > app-nodes.ini
export ANSIBLE_SSH_COMMON_ARGS='-o StrictHostKeyChecking=accept-new'
ansible -i app-nodes.ini app_nodes --private-key "$APP_KEY" \
  -m wait_for_connection -a 'timeout=300'
ansible-playbook -i app-nodes.ini --private-key "$APP_KEY" \
  ansible/prepare-node.yml
'''
        }
      }
    }
    stage('7 - Execute Docker Container') {
      steps {
        withCredentials([sshUserPrivateKey(credentialsId: 'app-ssh', keyFileVariable: 'APP_KEY')]) {
          sh '''#!/bin/bash
set -euo pipefail
export ANSIBLE_SSH_COMMON_ARGS='-o StrictHostKeyChecking=accept-new'
ansible-playbook -i app-nodes.ini --private-key "$APP_KEY" \
  ansible/run-container.yml -e "docker_image=$APP_IMAGE"
'''
        }
      }
    }
    stage('8 - Kubernetes Orchestration') {
      steps {
        withCredentials([sshUserPrivateKey(credentialsId: 'app-ssh', keyFileVariable: 'APP_KEY')]) {
          sh '''#!/bin/bash
set -euo pipefail
export ANSIBLE_SSH_COMMON_ARGS='-o StrictHostKeyChecking=accept-new'
ansible-playbook -i app-nodes.ini --private-key "$APP_KEY" \
  deploy-automation.yml \
  -e "docker_image=$APP_IMAGE" \
  -e "k8s_public_ip=$NODE_PUBLIC_IP"
'''
          echo "Kubernetes demo URL: http://${env.NODE_PUBLIC_IP}:31691"
        }
      }
    }
  }
  post {
    always {
      archiveArtifacts artifacts: 'selenium-results.txt,selenium-app.log', allowEmptyArchive: true
    }
  }
}
