#!/usr/bin/env bash
# Lab Jenkins'i Mac'te başlatır: http://127.0.0.1:8090 (kullanıcı: lab-admin).
# Jenkins ev dizini repoya commit edilmez (.git/jenkins-demo). Job, GitHub'daki
# feat/eks-platform branch'indeki Jenkinsfile'ı çalıştırır. Build için Docker
# Desktop açık olmalı.
set -euo pipefail
cd "$(dirname "$0")/../.."
export JENKINS_HOME="$PWD/.git/jenkins-demo"
export ORDER_DEMO_REPO=${ORDER_DEMO_REPO:-https://github.com/BeratDgan/cloud-native-order-platform.git}
docker info >/dev/null 2>&1 || echo "Uyarı: Docker çalışmıyor; image build aşaması başarısız olur." >&2
echo "Şifre: $JENKINS_HOME/password"
exec jenkins-lts --httpListenAddress=127.0.0.1 --httpPort=8090
