#!/bin/bash
# Run by Ansible as root on the Terraform-created Ubuntu 24.04 EC2 server.
# Follows the course Docker/Minikube steps; safe to rerun after later commits.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update -y
apt-get install -y ca-certificates curl wget gnupg conntrack socat iptables \
  apt-transport-https util-linux

# Docker: official repository steps from docker-install.txt.
if ! command -v docker >/dev/null 2>&1; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  cat >/etc/apt/sources.list.d/docker.sources <<DOCKERREPO
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
DOCKERREPO
  apt-get update -y
  apt-get install -y docker-ce docker-ce-cli containerd.io \
    docker-buildx-plugin docker-compose-plugin
fi
systemctl enable --now docker
systemctl enable --now containerd

# Networking prerequisites from the Minikube lab.
modprobe br_netfilter
printf 'br_netfilter\n' >/etc/modules-load.d/br_netfilter.conf
printf 'net.bridge.bridge-nf-call-iptables = 1\n' >/etc/sysctl.d/90-kubernetes-lab.conf
sysctl --system >/dev/null

# Configure containerd as the Kubernetes CRI runtime, using systemd cgroups.
if [[ ! -f /etc/containerd/config.toml ]] || ! grep -q 'SystemdCgroup = true' /etc/containerd/config.toml; then
  mkdir -p /etc/containerd
  containerd config default >/etc/containerd/config.toml
  sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml
  systemctl restart containerd
fi

# kubectl: stable client, rather than the older 1.31 lab binary used with 1.37 server.
if ! command -v kubectl >/dev/null 2>&1; then
  KUBECTL_VERSION=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
  curl -fsSLo /usr/local/bin/kubectl \
    "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"
  chmod +x /usr/local/bin/kubectl
fi

# Minikube .deb package from the course lab.
if ! command -v minikube >/dev/null 2>&1; then
  curl -fsSLo /tmp/minikube_latest_amd64.deb \
    https://storage.googleapis.com/minikube/releases/latest/minikube_latest_amd64.deb
  dpkg -i /tmp/minikube_latest_amd64.deb
fi

# crictl and CNI plugin steps from the course lab.
if ! command -v crictl >/dev/null 2>&1; then
  CRICTL_VERSION=v1.31.1
  curl -fsSLo /tmp/crictl.tar.gz \
    "https://github.com/kubernetes-sigs/cri-tools/releases/download/${CRICTL_VERSION}/crictl-${CRICTL_VERSION}-linux-amd64.tar.gz"
  tar -C /usr/local/bin -xzf /tmp/crictl.tar.gz
fi
if [[ ! -f /opt/cni/bin/bridge ]]; then
  CNI_VERSION=v1.9.0
  mkdir -p /opt/cni/bin
  curl -fsSLo /tmp/cni-plugins.tgz \
    "https://github.com/containernetworking/plugins/releases/download/${CNI_VERSION}/cni-plugins-linux-amd64-${CNI_VERSION}.tgz"
  tar -C /opt/cni/bin -xzf /tmp/cni-plugins.tgz
fi

# Same driver as your previous successful ansible-node2 Minikube lab.
if minikube status >/dev/null 2>&1; then
  echo 'Minikube is already running; keeping the existing cluster.'
else
  echo 'Starting Minikube with the none driver and containerd runtime...'
  minikube start --driver=none --container-runtime=containerd
fi

kubectl get nodes
printf 'SETUP_COMPLETE\n'
