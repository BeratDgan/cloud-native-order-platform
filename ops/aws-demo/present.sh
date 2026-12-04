#!/usr/bin/env bash
# Sunum öncesi kontrol ve tarayıcı bağlantıları.
#   bash ops/aws-demo/present.sh --check   # salt okunur hazırlık kontrolü
#   bash ops/aws-demo/present.sh           # port-forward'ları açar, Ctrl+C kapatır
# Adresler:
#   http://localhost:3000  Sipariş Masası (Istio ingress gateway üzerinden)
#   http://localhost:8081  Keycloak
#   https://localhost:8080 Argo CD
#   http://localhost:3001  Grafana
#   http://localhost:9090  Prometheus
#   http://localhost:9093  Alertmanager
set -euo pipefail
mode=${1:-serve}
if [[ "$mode" != serve && "$mode" != --check ]]; then
  echo "Kullanım: bash ops/aws-demo/present.sh [--check]" >&2
  exit 2
fi

aws_cli=(aws --profile cloud-native-lab --region eu-north-1 --no-cli-pager)
kc=(kubectl --context eks-cloud-native-lab)
k=("${kc[@]}" -n demo)

if ! "${aws_cli[@]}" sts get-caller-identity --query Account --output text >/dev/null; then
  echo "AWS oturumunu yenile: aws login --profile cloud-native-lab" >&2
  exit 1
fi
if ! "${kc[@]}" get --raw /readyz --request-timeout=8s >/dev/null; then
  echo "EKS API erişilemedi. Ağ bağlantısını ve cluster'ın izinli /32 IP adresini kontrol et." >&2
  exit 1
fi
desired=$("${aws_cli[@]}" eks describe-nodegroup --cluster-name cloud-native-lab --nodegroup-name lab-1a \
  --query nodegroup.scalingConfig.desiredSize --output text)
if [[ "$desired" -lt 2 ]]; then
  if [[ "$mode" == --check ]]; then
    echo "Worker sayısı $desired. Önce: bash ops/aws-demo/nodes.sh up" >&2
    exit 1
  fi
  bash "$(dirname "$0")/nodes.sh" up
fi

timeout=5m
if [[ "$mode" == --check ]]; then timeout=15s; fi
"${kc[@]}" wait --for=condition=Ready node --all --timeout="$timeout"
"${k[@]}" wait --for=condition=Ready externalsecret/postgres-credentials --timeout="$timeout"
for workload in statefulset/postgresql statefulset/kafka deployment/keycloak deployment/user-service \
  deployment/order-service-v1 deployment/order-service-v2; do
  "${k[@]}" rollout status "$workload" --timeout="$timeout"
done
"${k[@]}" wait --for=jsonpath='{.status.phase}'=Healthy rollout/web-app --timeout="$timeout"
unhealthy=$("${kc[@]}" -n argocd get applications -o jsonpath='{range .items[?(@.status.health.status!="Healthy")]}{.metadata.name}{" "}{end}')
if [[ -n "$unhealthy" ]]; then
  echo "Argo CD'de sağlıklı olmayan uygulamalar: $unhealthy" >&2
  [[ "$mode" == --check ]] && exit 1
fi
if [[ "$mode" == --check ]]; then
  echo "Hazır: node'lar, secret, uygulamalar ve Argo CD sağlıklı."
  exit
fi

pids=()
alive() { local pid; for pid in "${pids[@]}"; do kill -0 "$pid" 2>/dev/null || return 1; done; }
for port in 3000 8081 8080 3001 9090 9093; do
  if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "$port portu kullanımda. Önceki port-forward'ı kapat: lsof -nP -iTCP:$port -sTCP:LISTEN" >&2
    exit 1
  fi
done
forward() { "${kc[@]}" -n "$1" port-forward "$2" "$3" >/dev/null & pids+=($!); }
forward istio-system svc/istio-ingressgateway 3000:80
forward demo svc/keycloak 8081:8080
forward argocd svc/argocd-server 8080:443
forward monitoring svc/monitoring-grafana 3001:80
forward monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090
forward monitoring svc/monitoring-kube-prometheus-alertmanager 9093:9093
trap 'kill "${pids[@]}" 2>/dev/null || true' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

for ((attempt=0; attempt<30; attempt++)); do
  alive || { echo "Bir port-forward başlatılamadı." >&2; exit 1; }
  if curl --noproxy '*' -fsS --max-time 2 http://localhost:3000/healthz >/dev/null 2>&1 &&
     curl --noproxy '*' -fsS --max-time 2 http://localhost:8081/realms/orders/.well-known/openid-configuration >/dev/null 2>&1; then
    cat <<'MSG'
Demo hazır (Ctrl+C hepsini kapatır):
  Sipariş Masası  http://localhost:3000
  Keycloak        http://localhost:8081
  Argo CD         https://localhost:8080
  Grafana         http://localhost:3001
  Prometheus      http://localhost:9090
  Alertmanager    http://localhost:9093
MSG
    while alive; do sleep 2; done
    echo "Port-forward bağlantılarından biri kapandı." >&2
    exit 1
  fi
  sleep 1
done
echo "Yerel adresler zamanında yanıt vermedi." >&2
exit 1
