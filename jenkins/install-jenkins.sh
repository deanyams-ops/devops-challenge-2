#!/bin/bash
set -euxo pipefail

exec > >(tee /var/log/jenkins-install.log) 2>&1

# Update Ubuntu
apt-get update -y
apt-get upgrade -y

# Install Java 21 and required utilities
apt-get install -y \
  fontconfig \
  openjdk-21-jre \
  curl \
  wget \
  unzip \
  ca-certificates \
  gnupg \
  lsb-release

# Install Docker
install -m 0755 -d /etc/apt/keyrings

curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc

chmod a+r /etc/apt/keyrings/docker.asc

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update -y

apt-get install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

systemctl enable docker
systemctl start docker

# Install Jenkins LTS
install -m 0755 -d /etc/apt/keyrings

curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key \
  -o /etc/apt/keyrings/jenkins-keyring.asc

echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  > /etc/apt/sources.list.d/jenkins.list

apt-get update -y
apt-get install -y jenkins

# Allow Jenkins to use Docker
usermod -aG docker jenkins

# Install AWS CLI v2
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" \
  -o /tmp/awscliv2.zip

unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install

# Install kubectl
curl -fsSLo /usr/local/bin/kubectl \
  https://dl.k8s.io/release/v1.37.3/bin/linux/amd64/kubectl

chmod +x /usr/local/bin/kubectl

# Install Helm
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \
  -o /tmp/get-helm-3.sh

chmod 700 /tmp/get-helm-3.sh
/tmp/get-helm-3.sh

# Start Jenkins
systemctl enable jenkins
systemctl restart jenkins

echo "Jenkins installation completed."
