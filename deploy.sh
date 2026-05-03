#!/bin/bash
# Author: yuwei
# Description: 一键部署 K8s LNMP 栈
# Version: 1.0
# Usage: ./deploy.sh
set -euo pipefail

echo "Applying all K8s manifests..."

cd ~/k8s-lnmp
minikube kubectl -- apply -f .

