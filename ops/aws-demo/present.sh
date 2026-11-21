#!/usr/bin/env bash
set -euo pipefail
mode=${1:-serve}
if [[ "$mode" != serve && "$mode" != --check ]]; then
  echo "Usage: bash ops/aws-demo/present.sh [--check]" >&2
  exit 2
fi

aws_cli=(aws --profile cloud-native-lab --region eu-north-1 --no-cli-pager)
kc=(kubectl --context eks-cloud-native-lab)
k=("${kc[@]}" -n demo)
group=(--cluster-name cloud-native-lab --nodegroup-name lab)

if ! "${aws_cli[@]}" sts get-caller-identity --query Account --output text >/dev/null; then
  echo "AWS oturumunu yenile: aws login --profile cloud-native-lab" >&2
  exit 1
fi
if ! "${kc[@]}" get --raw /readyz --request-timeout=8s >/dev/null; then
  echo "EKS API erişilemedi. Ağ bağlantısını ve cluster'ın izinli /32 IP adresini kontrol et." >&2
  exit 1
fi
desired=$("${aws_cli[@]}" eks describe-nodegroup "${group[@]}" --query nodegroup.scalingConfig.desiredSize --output text)
if [[ "$desired" == 0 ]]; then
  if [[ "$mode" == --check ]]; then
    echo "Worker sayısı 0. Canlı prova için kontrol seçeneği olmadan çalıştır." >&2
    exit 1
  fi
  "${aws_cli[@]}" eks update-nodegroup-config "${group[@]}" --scaling-config minSize=1,maxSize=1,desiredSize=1 --query update.status --output text
  "${aws_cli[@]}" eks wait nodegroup-active "${group[@]}"
fi

for ((attempt=0; attempt<60; attempt++)); do
  if [[ -n "$("${kc[@]}" get nodes -o name --request-timeout=8s)" ]]; then break; fi
  if [[ "$mode" == --check ]]; then
    echo "Cluster'da worker görünmüyor." >&2
    exit 1
  fi
  sleep 5
done
timeout=3m
if [[ "$mode" == --check ]]; then timeout=10s; fi
"${kc[@]}" wait --for=condition=Ready node --all --timeout="$timeout"
"${k[@]}" wait --for=condition=Ready externalsecret/postgres-credentials --timeout="$timeout"
for workload in statefulset/postgresql statefulset/kafka deployment/keycloak deployment/user-service deployment/order-service-v1 deployment/web-app; do
  "${k[@]}" rollout status "$workload" --timeout="$timeout"
done
if [[ "$mode" == --check ]]; then
  echo "Canlı demo için gereken pod'lar ve Secret hazır."
  exit
fi

"${k[@]}" port-forward svc/keycloak 8081:8080 &
keycloak_pid=$!
"${k[@]}" port-forward svc/web-app 3000:3000 &
web_pid=$!
trap 'kill "$keycloak_pid" "$web_pid" 2>/dev/null || true' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
for ((attempt=0; attempt<30; attempt++)); do
  kill -0 "$keycloak_pid" "$web_pid" 2>/dev/null || { echo "Port-forward durdu. 3000 ve 8081 portlarını kontrol et." >&2; exit 1; }
  if curl --noproxy '*' -fsS --max-time 2 http://localhost:3000/healthz >/dev/null 2>&1 &&
     curl --noproxy '*' -fsS --max-time 2 http://localhost:8081/realms/orders/.well-known/openid-configuration >/dev/null 2>&1; then
    echo "Demo hazır: http://localhost:3000 — kapatmak için Ctrl+C"
    while kill -0 "$keycloak_pid" "$web_pid" 2>/dev/null; do sleep 2; done
    echo "Port-forward bağlantılarından biri kapandı." >&2
    exit 1
  fi
  sleep 1
done
echo "Yerel demo adresleri zamanında yanıt vermedi." >&2
exit 1
